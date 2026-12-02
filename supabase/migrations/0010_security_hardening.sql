-- ===========================================================================
-- Security hardening
--
-- This migration closes privilege-escalation, public-RPC, quota-abuse and
-- unbounded-write paths in the earlier migrations. It is intentionally additive
-- so it can be applied safely after the existing schema has been deployed.
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- Admin identity: user_metadata is user-controlled and must never grant access.
-- ---------------------------------------------------------------------------
create or replace function public.is_admin()
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select exists (
    select 1 from public.admin_users where user_id = auth.uid()
  ) or (coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') = 'admin');
$$;

revoke execute on function public.is_admin() from anon;
grant execute on function public.is_admin() to authenticated;

-- ---------------------------------------------------------------------------
-- Atomic request limiter used by Edge Functions through the service role.
-- ---------------------------------------------------------------------------
create table if not exists public.api_rate_limits (
  bucket         text        not null,
  subject        text        not null,
  window_started timestamptz not null default now(),
  request_count  integer     not null default 0,
  updated_at     timestamptz not null default now(),
  primary key (bucket, subject)
);

alter table public.api_rate_limits enable row level security;
revoke all on public.api_rate_limits from anon, authenticated;

create or replace function public.consume_api_rate_limit(
  p_bucket text,
  p_subject text,
  p_limit integer,
  p_window_seconds integer
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  current_count integer;
begin
  if p_bucket is null or length(p_bucket) > 80 or
     p_subject is null or length(p_subject) > 128 or
     p_limit < 1 or p_window_seconds < 1 then
    raise exception 'invalid rate-limit arguments' using errcode = '22023';
  end if;

  insert into public.api_rate_limits (
    bucket, subject, window_started, request_count, updated_at
  ) values (
    p_bucket, p_subject, now(), 1, now()
  )
  on conflict (bucket, subject) do update
    set window_started = case
      when now() >= public.api_rate_limits.window_started +
        (p_window_seconds::text || ' seconds')::interval
        then now()
      else public.api_rate_limits.window_started
    end,
    request_count = case
      when now() >= public.api_rate_limits.window_started +
        (p_window_seconds::text || ' seconds')::interval
        then 1
      else public.api_rate_limits.request_count + 1
    end,
    updated_at = now()
  returning request_count into current_count;

  return current_count <= p_limit;
end;
$$;

revoke all on function public.consume_api_rate_limit(text, text, integer, integer)
  from public, anon, authenticated;
grant execute on function public.consume_api_rate_limit(text, text, integer, integer)
  to service_role;

create or replace function public.cleanup_api_rate_limits()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  removed integer;
begin
  delete from public.api_rate_limits
   where updated_at < now() - interval '2 hours';
  get diagnostics removed = row_count;
  return removed;
end;
$$;

revoke all on function public.cleanup_api_rate_limits() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- No client-owned tracking rows. Edge Functions use the service role instead.
-- ---------------------------------------------------------------------------
drop policy if exists "tracked insert" on public.tracked_trains;
drop policy if exists "tracked update" on public.tracked_trains;
drop policy if exists "tracked read" on public.tracked_trains;

-- ---------------------------------------------------------------------------
-- Internal quota and maintenance functions must not be callable by clients.
-- ---------------------------------------------------------------------------
revoke all on function public.railkit_increment_usage(text)
  from public, anon, authenticated;
revoke all on function public.railradar_increment_usage(text)
  from public, anon, authenticated;
revoke all on function public.refresh_cell_tower_locations()
  from public, anon, authenticated;
revoke all on function public.train_names_cleanup()
  from public, anon, authenticated;
revoke all on function public.chat_purge_expired()
  from public, anon, authenticated;

grant execute on function public.railkit_increment_usage(text) to service_role;
grant execute on function public.railradar_increment_usage(text) to service_role;

-- Reserve quota before the upstream request, making the budget race-safe under
-- concurrent cache misses. A negative result means the limit was already reached.
create or replace function public.railkit_try_reserve_usage(
  p_month text,
  p_limit integer
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  new_count integer;
begin
  insert into public.railkit_usage (month, call_count, updated_at)
  values (p_month, 1, now())
  on conflict (month) do update
    set call_count = public.railkit_usage.call_count + 1,
        updated_at = now()
    where public.railkit_usage.call_count < p_limit
  returning call_count into new_count;
  return coalesce(new_count, -1);
end;
$$;

revoke all on function public.railkit_try_reserve_usage(text, integer)
  from public, anon, authenticated;
grant execute on function public.railkit_try_reserve_usage(text, integer)
  to service_role;

create or replace function public.railradar_try_reserve_usage(
  p_day text,
  p_limit integer
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  new_count integer;
begin
  insert into public.railradar_usage (day, call_count, updated_at)
  values (p_day, 1, now())
  on conflict (day) do update
    set call_count = public.railradar_usage.call_count + 1,
        updated_at = now()
    where public.railradar_usage.call_count < p_limit
  returning call_count into new_count;
  return coalesce(new_count, -1);
end;
$$;

revoke all on function public.railradar_try_reserve_usage(text, integer)
  from public, anon, authenticated;
grant execute on function public.railradar_try_reserve_usage(text, integer)
  to service_role;

-- ---------------------------------------------------------------------------
-- Moderation detectors retain their admin functionality but cannot be called by
-- anonymous users or used to bypass the base-table RLS policy.
-- ---------------------------------------------------------------------------
alter function public.detect_suspicious_cell_logs(integer)
  rename to detect_suspicious_cell_logs_internal;
alter function public.detect_suspicious_coach_reports(integer)
  rename to detect_suspicious_coach_reports_internal;
alter function public.detect_suspicious_crowd_data(integer, text)
  rename to detect_suspicious_crowd_data_internal;

revoke all on function public.detect_suspicious_cell_logs_internal(integer)
  from public, anon, authenticated;
revoke all on function public.detect_suspicious_coach_reports_internal(integer)
  from public, anon, authenticated;
revoke all on function public.detect_suspicious_crowd_data_internal(integer, text)
  from public, anon, authenticated;

create function public.detect_suspicious_cell_logs(limit_count integer default 100)
returns table (
  log_id uuid, device_id text, train_number text, lat double precision,
  lng double precision, observed_at timestamptz, suspicious_reason text,
  is_flagged boolean
)
language plpgsql
security invoker
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'admin access required' using errcode = '42501';
  end if;
  return query select * from public.detect_suspicious_cell_logs_internal(
    least(greatest(coalesce(limit_count, 100), 1), 100)
  );
end;
$$;

create function public.detect_suspicious_coach_reports(limit_count integer default 100)
returns table (
  report_id uuid, device_id text, train_number text, journey_date date,
  coach_code text, category text, note text, lat double precision,
  lng double precision, created_at timestamptz, suspicious_reason text,
  is_flagged boolean
)
language plpgsql
security invoker
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'admin access required' using errcode = '42501';
  end if;
  return query select * from public.detect_suspicious_coach_reports_internal(
    least(greatest(coalesce(limit_count, 100), 1), 100)
  );
end;
$$;

create function public.detect_suspicious_crowd_data(
  limit_count integer default 100,
  source_filter text default null
)
returns table (
  source text, record_id uuid, device_id text, train_number text,
  journey_date date, detail text, lat double precision, lng double precision,
  observed_at timestamptz, suspicious_reason text, is_flagged boolean
)
language plpgsql
security invoker
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'admin access required' using errcode = '42501';
  end if;
  if source_filter is not null and source_filter not in
    ('cell_tower_logs', 'coach_condition_reports') then
    raise exception 'invalid source filter' using errcode = '22023';
  end if;
  return query select * from public.detect_suspicious_crowd_data_internal(
    least(greatest(coalesce(limit_count, 100), 1), 100), source_filter
  );
end;
$$;

revoke all on function public.detect_suspicious_cell_logs(integer)
  from public, anon;
revoke all on function public.detect_suspicious_coach_reports(integer)
  from public, anon;
revoke all on function public.detect_suspicious_crowd_data(integer, text)
  from public, anon;
grant execute on function public.detect_suspicious_cell_logs(integer) to authenticated;
grant execute on function public.detect_suspicious_coach_reports(integer) to authenticated;
grant execute on function public.detect_suspicious_crowd_data(integer, text) to authenticated;

-- Re-check the account attestation at message time as well as at room join. A
-- user must not be able to join while attested adult, change the attestation,
-- and continue posting through an already-verified participant row.
create or replace function public.chat_post_message(
  p_chat       uuid,
  p_kind       public.chat_message_kind,
  p_body       text default null,
  p_preset_key text default null,
  p_image_path text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  me       public.chat_participants;
  room     public.journey_chats;
  recent   integer;
  new_id   uuid;
  clean    text;
begin
  if not exists (
    select 1 from public.chat_users
     where user_id = auth.uid() and is_adult = true
  ) then
    raise exception 'adult age attestation required' using errcode = '42501';
  end if;

  select * into room from public.journey_chats where id = p_chat;
  if room.id is null then
    raise exception 'no such chat' using errcode = 'P0002';
  end if;
  if room.expires_at <= now() then
    raise exception 'this journey chat has expired' using errcode = '22023';
  end if;
  if room.locked then
    raise exception 'this journey chat is closed' using errcode = '42501';
  end if;

  select * into me from public.chat_participants
   where chat_id = p_chat and user_id = auth.uid();
  if me.id is null then
    raise exception 'not a participant of this chat' using errcode = '42501';
  end if;
  if me.verification_status <> 'verified' then
    raise exception 'journey not verified' using errcode = '42501';
  end if;
  if me.muted_until is not null and me.muted_until > now() then
    raise exception 'you are muted in this chat' using errcode = '42501';
  end if;

  select count(*) into recent
    from public.chat_messages
   where participant_id = me.id
     and created_at > now() - interval '1 minute';
  if recent >= 10 then
    raise exception 'slow down: too many messages' using errcode = '54000';
  end if;

  if p_kind = 'image' then
    raise exception 'image messages are not enabled' using errcode = '0A000';
  end if;

  clean := btrim(regexp_replace(coalesce(p_body, ''), '[[:cntrl:]]', ' ', 'g'));
  if clean = '' then
    raise exception 'empty message' using errcode = '22023';
  end if;
  if length(clean) > 500 then
    raise exception 'message too long' using errcode = '22001';
  end if;

  insert into public.chat_messages (chat_id, participant_id, kind, body, preset_key)
  values (p_chat, me.id, p_kind, clean, p_preset_key)
  returning id into new_id;

  update public.chat_participants
     set last_seen_at = now()
   where id = me.id;
  return new_id;
end;
$$;

revoke execute on function public.chat_post_message(
  uuid, public.chat_message_kind, text, text, text
) from anon;
grant execute on function public.chat_post_message(
  uuid, public.chat_message_kind, text, text, text
) to authenticated;

create or replace function public.chat_can_read(p_chat uuid)
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select exists (
    select 1
      from public.chat_participants p
      join public.journey_chats c on c.id = p.chat_id
      join public.chat_users u on u.user_id = p.user_id
     where p.chat_id = p_chat
       and p.user_id = auth.uid()
       and u.is_adult = true
       and p.verification_status = 'verified'
       and c.expires_at > now()
  );
$$;

create or replace function public.chat_can_post(p_chat uuid)
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select exists (
    select 1
      from public.chat_participants p
      join public.journey_chats c on c.id = p.chat_id
      join public.chat_users u on u.user_id = p.user_id
     where p.chat_id = p_chat
       and p.user_id = auth.uid()
       and u.is_adult = true
       and p.verification_status = 'verified'
       and (p.muted_until is null or p.muted_until <= now())
       and c.locked = false
       and c.expires_at > now()
  );
$$;

-- ---------------------------------------------------------------------------
-- PNR cache retention. PNR responses are sensitive and expire quickly.
-- ---------------------------------------------------------------------------
create or replace function public.cleanup_sensitive_railkit_cache()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  removed integer;
begin
  delete from public.railkit_cache
   where method = 'pnr'
     and cached_at < now() - interval '10 minutes';
  get diagnostics removed = row_count;
  return removed;
end;
$$;

revoke all on function public.cleanup_sensitive_railkit_cache()
  from public, anon, authenticated;
