-- ===========================================================================
-- My Train — train name cache (BOUNDED TTL)
--
-- WHAT THIS SOLVES. Every provider the app can reach returns Indian Railways'
-- 16-character name field — `CAPE SBC EXPRESS`, `TVCN MYS EXP`, `QLN UBL SPL` —
-- which a passenger scanning a results list cannot read. RailRadar is the only
-- source with the current full name ("KSR Bengaluru Express"), but its budget is
-- 50 requests per DAY, so it can never name a fifteen-row search result.
--
-- The client therefore ships a bundled name asset (assets/data/train_names.json,
-- 4,861 of roughly 14,000 services, gathered 2016). This table closes the gap for
-- the trains people actually use, with CURRENT names, and shares one lookup
-- across every user.
--
-- IT COSTS NO NEW RAILRADAR CALLS. `railradar_cache` already stores whole
-- `route_detail:<number>` payloads, and each one contains `data.train.name` — the
-- name was already paid for and was being discarded when the 24h route cache
-- expired. This table is written as a side effect of route fetches that happen
-- anyway (see `_shared/railradar.ts`) and seeded from what is already cached.
--
-- WHY THE TTL IS BOUNDED AT 90 DAYS, AND NOT ABSENT. Train names effectively
-- never change, so an indefinite store would be the technically obvious choice.
-- It is deliberately not that: retaining a commercial provider's data forever and
-- serving it to a whole user base is redistribution rather than caching, and a
-- 90-day expiry keeps this in the same category as the 24h response cache next to
-- it — ordinary API caching, bounded and self-clearing.
--
-- The expiry costs almost nothing in practice because every write REFRESHES it
-- (see the write-back). A train anyone tracks stays named; only trains nobody has
-- touched for 90 days fall out, and those are re-learned the next time someone
-- opens one.
--
-- Security: same posture as `railradar_cache`. RLS is enabled with NO policies,
-- so anon and authenticated clients cannot read or write this table directly —
-- the `train-names` Edge Function reads it with the service role. Provider-derived
-- data is not exposed as a public table.
-- ===========================================================================

-- How long a learned name is served for. Kept as a column default so a bare
-- insert cannot accidentally create a row that never expires.
create table if not exists public.train_names (
  train_number text        primary key,
  name         text        not null,

  -- Which provider named it. Mirrors the client's `TrainNameSource` so the app
  -- can rank a remote name against its own bundled one rather than assuming.
  -- 'railradar' is the only writer today; the column exists so a second source
  -- does not require a migration.
  source       text        not null default 'railradar',

  updated_at   timestamptz not null default now(),
  expires_at   timestamptz not null default (now() + interval '90 days')
);

-- Read path filters on expiry, and the cleanup job scans it.
create index if not exists train_names_expiry_idx
  on public.train_names (expires_at);

-- ---------------------------------------------------------------------------
-- Backfill from the existing route cache.
--
-- Free names for every train already fetched: the payloads are sitting in
-- `railradar_cache` right now. Shape is
-- `{ train: { number, name, ... }, route: [...] }` — see the header of
-- `lib/data/railradar_mappers.dart`, where the same fields are read.
--
-- `expires_at` IS SET FROM NOW, NOT FROM THE CACHE ROW. The source row's own
-- expiry is a 24h route TTL that may already have passed; inheriting it would
-- backfill rows that are dead on arrival. What is being dated here is when the
-- NAME entered this table, not when the route response was cached.
--
-- Only rows with a usable number and a non-empty name are taken, so a
-- `{success:false}` body or a partial payload contributes nothing.
--
-- `distinct on` IS LOAD-BEARING, NOT TIDINESS. Cache keys are
-- `route_detail:<number>`, so today there is one row per train — but the number
-- deduplicated here is the one INSIDE the payload, which nothing constrains to be
-- unique across keys. Two rows resolving to the same train_number would not be
-- absorbed by the `on conflict` clause below: Postgres raises "ON CONFLICT DO
-- UPDATE command cannot affect row a second time" for a duplicate arriving in the
-- SAME statement, and the whole migration would abort. Newest cache row wins.
-- ---------------------------------------------------------------------------
insert into public.train_names (train_number, name, source, updated_at, expires_at)
select distinct on (btrim(c.response_json -> 'train' ->> 'number'))
  btrim(c.response_json -> 'train' ->> 'number')          as train_number,
  btrim(c.response_json -> 'train' ->> 'name')            as name,
  'railradar'                                             as source,
  now()                                                   as updated_at,
  now() + interval '90 days'                              as expires_at
from public.railradar_cache c
where c.method = 'route_detail'
  and c.response_json -> 'train' ->> 'number' is not null
  and btrim(c.response_json -> 'train' ->> 'number') ~ '^[0-9]{4,5}$'
  and btrim(coalesce(c.response_json -> 'train' ->> 'name', '')) <> ''
-- The de-duplicating expression is repeated verbatim rather than referenced by
-- its output alias: `distinct on` requires the leftmost `order by` term to be the
-- same expression, and spelling both out makes that true by construction.
order by btrim(c.response_json -> 'train' ->> 'number'), c.cached_at desc
-- Re-runnable: the migration may be applied to a database that already has rows
-- (a re-push, or a manual seed), and a fresher payload should win rather than
-- error.
on conflict (train_number) do update
  set name       = excluded.name,
      source     = excluded.source,
      updated_at = excluded.updated_at,
      expires_at = excluded.expires_at;

-- ---------------------------------------------------------------------------
-- Cleanup. Deletes expired rows so the table does not accumulate dead weight.
--
-- Returns the number of rows removed so the scheduled job's history in
-- `cron.job_run_details` shows whether it is doing anything.
--
-- `security definer` for the same reason as `railradar_increment_usage`: the
-- table has RLS on with no policies, so the function must run as its owner.
-- ---------------------------------------------------------------------------
create or replace function public.train_names_cleanup()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  removed integer;
begin
  delete from public.train_names
  where expires_at < now();
  get diagnostics removed = row_count;
  return removed;
end;
$$;

alter table public.train_names enable row level security;
