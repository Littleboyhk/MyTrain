# My Train — real data backend (Supabase)

Two layers:
- **Layer 1** — cached RapidAPI baseline (`train_status`, refreshed by cron only for
  trains people are actually tracking).
- **Layer 2** — opt-in crowdsourced GPS/cell positions (`crowd_positions` →
  aggregated median → `crowd_verified_position`).

The Flutter client talks **only** to Supabase — never to RapidAPI directly.

---

## 0. Rotate the leaked key first
The RapidAPI key shared in chat is compromised. Rotate it in the RapidAPI
dashboard and use the new one below. Never put it in the client or git.

## 1. Create the schema
```bash
supabase db push          # applies supabase/migrations/0001_init.sql
```
This applies all migrations, including `0010_security_hardening.sql`. Do not
deploy the Edge Functions before the database migration: the public write paths
fail closed until their rate-limit and route-validation tables are available.

## 2. Set Edge Function secrets (server-side only)
```bash
supabase secrets set RAPIDAPI_KEY=<your_new_key>
supabase secrets set RAPIDAPI_HOST=irctc1.p.rapidapi.com
supabase secrets set POSITION_HASH_SALT=<any_long_random_string>
# SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY are injected automatically.
```
The service-role key is used only by scheduled internal functions. It must never
be placed in Flutter, `.env`, or a client request.
> Confirm the real endpoint path + JSON field names of your RapidAPI provider
> and adjust `functions/_shared/rapidapi.ts` (`normalize()` / the URL) to match.

## 3. Deploy functions
```bash
supabase functions deploy fetch-train-status
supabase functions deploy refresh-active-trains
supabase functions deploy submit-position
supabase functions deploy aggregate-crowd-position
supabase functions deploy cleanup-old-positions
```

## 4. Schedule crons
Enable `pg_cron` + `pg_net` (Dashboard → Database → Extensions), then edit
`supabase/cron.sql` (fill `<PROJECT_REF>` + store the service key in Vault) and
run it once in the SQL editor.

## 5. Point the app at Supabase
```bash
flutter run \
  --dart-define=SUPABASE_URL=https://<PROJECT_REF>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<anon_key>
```
Without these defines the app runs in **mock mode** (local simulation, no network).

---

## Test crowd aggregation with 2 simulated riders (before real GPS)

Insert two pings for the same train+date within 5 minutes (service role / SQL
editor). Use slightly different coordinates so the median is meaningful:

```sql
insert into public.crowd_positions (train_number, journey_date, lat, lng, accuracy, source, user_hash)
values
  ('12951', current_date, 19.0760, 72.8777, 30, 'gps', 'rider_a'),
  ('12951', current_date, 19.0768, 72.8781, 40, 'gps', 'rider_b');
```

Then invoke the aggregator (or wait for the 2-min cron):
```bash
curl -X POST https://<PROJECT_REF>.functions.supabase.co/aggregate-crowd-position \
  -H "Authorization: Bearer <SERVICE_ROLE_KEY>"
```

Confirm a row appears with the **median** position and `sample_count = 2`:
```sql
select * from public.crowd_verified_position where train_number = '12951';
-- lat ≈ 19.0764, lng ≈ 72.8779, sample_count = 2
```

Add a 3rd outlier ping far away and re-run — the median should barely move,
proving outlier resistance vs a mean.

## Data retention
`crowd_positions` rows auto-delete after 48h (cron). Only aggregated positions
and historical delay stats persist.

---

# RailKit integration (real train data)

RailKit exposes a documented REST API. This Flutter app calls it only through
Supabase Edge Functions, where the `RAILKIT_API_KEY` secret stays server-side:
the device never receives the provider key.

The shared client is `supabase/functions/_shared/railkit.ts`; it uses
`https://api.railkit.in`, the `x-api-key` header, and the current `/api/v1/...`
routes. The app's main functions are `search-trains`, `train-info`,
`track-train`, `pnr-status`, `train-history`, `live-at-station`,
`seat-availability`, `fare-lookup`, and `cancel-list`.

## 1. Schema
```bash
supabase db push          # applies supabase/migrations/0002_railkit_cache.sql
```
Adds `railkit_cache`, `railkit_usage` (monthly counter), `railkit_api_log`
(one row per REAL call), and `railkit_increment_usage()`.

## 2. Set the key as a secret (server-side only)
```bash
supabase secrets set RAILKIT_API_KEY=<your_railkit_key>
supabase secrets set RAILKIT_MONTHLY_LIMIT=<server_budget>
```

## 3. Deploy the proxy functions
```bash
supabase functions deploy search-trains
supabase functions deploy train-info
supabase functions deploy track-train
supabase functions deploy pnr-status
supabase functions deploy train-history
supabase functions deploy live-at-station
supabase functions deploy seat-availability
supabase functions deploy fare-lookup
supabase functions deploy cancel-list
```

## 4. Point the app at Supabase
With `SUPABASE_URL` / `SUPABASE_ANON_KEY` set, train search treats RailKit as
authoritative: a valid empty result stays empty and provider errors are surfaced
instead of silently showing stale catalog rows. Without these defines, local
development retains the legacy RapidAPI/catalog path.

## Caching (server-side, per method)
Every RailKit proxy uses `cachedCall`. Only a true cache miss spends an upstream
request, and each response includes `cached` plus `usage:{count,limit,warn}`.

| Method | TTL | Cache key includes |
|---|---:|---|
| `search` | 1 h | origin, destination, optional journey date |
| `train_info` | 12 h | train number |
| `track` | 20 s | train number, journey date |
| `pnr` | 2 min | PNR |
| `train_history` | 6 h | train number, journey date |
| `live_at_station` | 1 min | station, hours |
| `availability` | 2 min | train, route, date, class, quota |
| `fare` | 4 h | train, route, date, class, quota |
| `cancel_list` | 10 min | current list |

The self-imposed monthly guard serves stale cache when possible and otherwise
returns `429 quota_exceeded`; it does not fabricate a response.

## Careful testing
Real requests spend provider quota. Test one route first, inspect the response,
and avoid loops or automatic retries.
```bash
curl -s -X POST "https://<PROJECT_REF>.functions.supabase.co/search-trains" \
  -H "Authorization: Bearer <ANON_KEY>" \
  -H "Content-Type: application/json" \
  -d '{"from":"KYJ","to":"SBC","date":"2026-10-24"}'
```
Inspect the cached raw data and usage without making another RailKit request:
```sql
select cache_key, response_json
from public.railkit_cache
order by cached_at desc;

select * from public.railkit_usage order by month desc;
select * from public.railkit_api_log order by called_at desc limit 20;
```
