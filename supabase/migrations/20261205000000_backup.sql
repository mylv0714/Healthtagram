-- 기기 데이터 백업: 운동 기록 / 내 종목·루틴·코치 설정
-- 본인만 읽고 쓸 수 있다. 앱은 로그인 상태일 때 자동으로 올리고, 새 기기에서 내려받아 합친다.

-- 운동 1회 = 1행 (앱의 WorkoutRecord JSON 그대로)
create table public.workouts (
  user_id uuid not null references public.profiles (id) on delete cascade default auth.uid(),
  id text not null,
  started_at timestamptz not null,
  data jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, id)
);

create index workouts_user_started on public.workouts (user_id, started_at desc);

alter table public.workouts enable row level security;
create policy "own workouts" on public.workouts for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- 사람당 1행: 내 종목·루틴·코치 설정 (기기에서 마지막으로 바꾼 쪽이 이긴다)
create table public.user_library (
  user_id uuid primary key references public.profiles (id) on delete cascade default auth.uid(),
  exercises jsonb,
  routines jsonb,
  settings jsonb,
  -- 기기에서 마지막으로 바꾼 시각 (서버 시각이 아니라 앱이 보낸 값으로 비교)
  changed_at timestamptz not null,
  updated_at timestamptz not null default now()
);

alter table public.user_library enable row level security;
create policy "own library" on public.user_library for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
