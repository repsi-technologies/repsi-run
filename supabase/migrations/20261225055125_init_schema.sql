-- Runs, their GPS tracks, and one training plan and settings record per runner.
create table public.runs (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  started_at timestamptz not null,
  moving_ms bigint not null,
  elapsed_ms bigint not null,
  distance_m double precision not null,
  elevation_gain_m double precision not null default 0,
  calories integer not null default 0,
  run_type text not null default 'free'
    check (run_type in ('free', 'easy', 'long', 'tempo', 'intervals', 'race')),
  title text not null default '',
  notes text not null default '',
  effort smallint check (effort between 1 and 10),
  workout_id text,
  splits jsonb not null default '[]'::jsonb,
  best_efforts jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);
create index runs_user_started_idx on public.runs (user_id, started_at desc);

-- GPS points are large, so they live apart from the run summary.
create table public.run_tracks (
  run_id uuid primary key references public.runs (id) on delete cascade,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  points jsonb not null default '[]'::jsonb
);
create index run_tracks_user_idx on public.run_tracks (user_id);

create table public.plans (
  user_id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  data jsonb not null,
  updated_at timestamptz not null default now()
);

create table public.profiles (
  user_id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  data jsonb not null,
  updated_at timestamptz not null default now()
);

-- Every runner sees and changes only their own rows.
alter table public.runs enable row level security;
alter table public.run_tracks enable row level security;
alter table public.plans enable row level security;
alter table public.profiles enable row level security;

create policy "Runners manage their own runs" on public.runs
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "Runners manage their own tracks" on public.run_tracks
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check (
    (select auth.uid()) = user_id
    and exists (
      select 1 from public.runs r
      where r.id = run_id and r.user_id = (select auth.uid())
    )
  );

create policy "Runners manage their own plan" on public.plans
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "Runners manage their own settings" on public.profiles
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Signed-out visitors get nothing; signed-in runners get plain read and write.
revoke all on public.runs, public.run_tracks, public.plans, public.profiles
  from anon, authenticated;
grant select, insert, update, delete
  on public.runs, public.run_tracks, public.plans, public.profiles
  to authenticated;
