-- Healthtagram 초기 스키마
-- 원칙: 앱에는 공개(anon/publishable) 키만 들어가므로 모든 테이블은 RLS 로 보호한다.
--       출석 시각·거리처럼 속이면 안 되는 값은 서버(트리거)가 정한다.

-- ───────────────────────────── 프로필
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  nickname text not null unique check (char_length(nickname) between 2 and 16),
  bio text not null default '' check (char_length(bio) <= 80),
  palette smallint not null default 0,
  -- 위치 인증용 내 헬스장
  gym_name text,
  gym_lat double precision,
  gym_lng double precision,
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;
create policy "profiles readable by signed-in users" on public.profiles for select to authenticated using (true);
create policy "insert own profile" on public.profiles for insert to authenticated with check (id = auth.uid());
create policy "update own profile" on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- ───────────────────────────── 팔로우
create table public.follows (
  follower uuid not null references public.profiles (id) on delete cascade,
  followee uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (follower, followee),
  check (follower <> followee)
);

alter table public.follows enable row level security;
create policy "follows readable" on public.follows for select to authenticated using (true);
create policy "follow as self" on public.follows for insert to authenticated with check (follower = auth.uid());
create policy "unfollow as self" on public.follows for delete to authenticated using (follower = auth.uid());

-- ───────────────────────────── 크루
create table public.crews (
  id uuid primary key default gen_random_uuid(),
  name text not null unique check (char_length(name) between 2 and 20),
  type text not null default 'goal' check (type in ('gym', 'area', 'goal')),
  description text not null default '' check (char_length(description) <= 80),
  emblem text not null default '💪',
  palette smallint not null default 0,
  -- 주간 챌린지: 크루원 전체가 이번 주에 채울 출석 횟수 (0 이면 멤버 수 × 3)
  weekly_target int not null default 0 check (weekly_target >= 0),
  owner uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now()
);

create table public.crew_members (
  crew_id uuid not null references public.crews (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  role text not null default 'member' check (role in ('owner', 'member')),
  joined_at timestamptz not null default now(),
  primary key (crew_id, user_id)
);

create index crew_members_user on public.crew_members (user_id);

alter table public.crews enable row level security;
alter table public.crew_members enable row level security;

create policy "crews readable" on public.crews for select to authenticated using (true);
create policy "create crew as owner" on public.crews for insert to authenticated with check (owner = auth.uid());
create policy "owner edits crew" on public.crews for update to authenticated using (owner = auth.uid()) with check (owner = auth.uid());
create policy "owner deletes crew" on public.crews for delete to authenticated using (owner = auth.uid());

create policy "members readable" on public.crew_members for select to authenticated using (true);
create policy "join as self" on public.crew_members for insert to authenticated with check (user_id = auth.uid() and role = 'member');
create policy "leave as self" on public.crew_members for delete to authenticated using (user_id = auth.uid());

-- 크루를 만들면 만든 사람이 owner 로 자동 가입
create function public.crew_owner_join() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.crew_members (crew_id, user_id, role) values (new.id, new.owner, 'owner');
  return new;
end $$;

create trigger crews_owner_join after insert on public.crews
for each row execute function public.crew_owner_join();

-- ───────────────────────────── 출석 인증
create table public.checkins (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade default auth.uid(),
  method text not null check (method in ('gps', 'photo', 'workout')),
  gym_name text not null default '헬스장',
  -- 위치 인증: 앱이 보낸 좌표. 거리는 서버가 프로필의 헬스장 좌표로 계산한다.
  lat double precision,
  lng double precision,
  distance_m int,
  photo_path text,
  shared boolean not null default false,
  caption text not null default '' check (char_length(caption) <= 200),
  -- 서버 시각 (앱이 보낸 값은 트리거가 덮어씀)
  created_at timestamptz not null default now(),
  local_date date not null default (now() at time zone 'Asia/Seoul')::date,
  unique (user_id, local_date)
);

create index checkins_date on public.checkins (local_date);

alter table public.checkins enable row level security;
create policy "shared or own checkins readable" on public.checkins for select to authenticated using (shared or user_id = auth.uid());
create policy "check in as self" on public.checkins for insert to authenticated with check (user_id = auth.uid());
-- 수정은 공유 여부·한마디만 (트리거가 나머지를 막음)
create policy "share own checkin" on public.checkins for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

create function public.checkins_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  g record;
  d double precision;
begin
  if tg_op = 'INSERT' then
    new.created_at := now();
    new.local_date := (now() at time zone 'Asia/Seoul')::date;
    if new.method = 'gps' then
      select gym_lat, gym_lng, gym_name into g from public.profiles where id = new.user_id;
      if g.gym_lat is null or new.lat is null or new.lng is null then
        raise exception 'gym_not_set' using errcode = 'P0001';
      end if;
      -- 하버사인 거리 (m)
      d := 2 * 6371000 * asin(sqrt(
        power(sin(radians(new.lat - g.gym_lat) / 2), 2) +
        cos(radians(g.gym_lat)) * cos(radians(new.lat)) * power(sin(radians(new.lng - g.gym_lng) / 2), 2)
      ));
      if d > 200 then
        raise exception 'too_far:%', round(d) using errcode = 'P0001';
      end if;
      new.distance_m := round(d);
      new.gym_name := coalesce(g.gym_name, new.gym_name);
    end if;
  else
    -- 이미 기록된 출석은 시각·방법·위치를 바꿀 수 없다
    new.created_at := old.created_at;
    new.local_date := old.local_date;
    new.method := old.method;
    new.lat := old.lat;
    new.lng := old.lng;
    new.distance_m := old.distance_m;
    new.gym_name := old.gym_name;
    new.photo_path := old.photo_path;
    new.user_id := old.user_id;
  end if;
  return new;
end $$;

create trigger checkins_guard before insert or update on public.checkins
for each row execute function public.checkins_guard();

-- 연속 출석 일수 (오늘 또는 어제까지 이어진 날 수)
create function public.checkin_streak(uid uuid) returns int
language plpgsql stable security definer set search_path = public as $$
declare
  d date := (now() at time zone 'Asia/Seoul')::date;
  n int := 0;
begin
  if not exists (select 1 from public.checkins where user_id = uid and local_date = d) then
    d := d - 1;
  end if;
  while exists (select 1 from public.checkins where user_id = uid and local_date = d) loop
    n := n + 1;
    d := d - 1;
  end loop;
  return n;
end $$;

-- 가입 전 닉네임 중복 확인 (로그인 전에도 호출 가능, 존재 여부만 알려줌)
create function public.nickname_available(nick text) returns boolean
language sql stable security definer set search_path = public as $$
  select not exists (select 1 from public.profiles where lower(nickname) = lower(trim(nick)))
$$;

grant execute on function public.nickname_available(text) to anon, authenticated;

-- ───────────────────────────── 게시물 / 리액션
create table public.posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade default auth.uid(),
  type text not null check (type in ('workout', 'checkin', 'body', 'free')),
  caption text not null default '' check (char_length(caption) <= 500),
  -- 오운완 요약 / 출석 카드 등 (앱이 그리는 카드 데이터)
  payload jsonb not null default '{}'::jsonb,
  checkin_id uuid references public.checkins (id) on delete cascade,
  photo_path text,
  created_at timestamptz not null default now()
);

create index posts_created on public.posts (created_at desc);
create index posts_user on public.posts (user_id, created_at desc);

create table public.post_crews (
  post_id uuid not null references public.posts (id) on delete cascade,
  crew_id uuid not null references public.crews (id) on delete cascade,
  primary key (post_id, crew_id)
);

create table public.reactions (
  post_id uuid not null references public.posts (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade default auth.uid(),
  kind text not null check (kind in ('fire', 'muscle', 'clap')),
  created_at timestamptz not null default now(),
  primary key (post_id, user_id, kind)
);

alter table public.posts enable row level security;
alter table public.post_crews enable row level security;
alter table public.reactions enable row level security;

create policy "posts readable" on public.posts for select to authenticated using (true);
create policy "post as self" on public.posts for insert to authenticated with check (user_id = auth.uid());
create policy "edit own post" on public.posts for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "delete own post" on public.posts for delete to authenticated using (user_id = auth.uid());

create policy "post crews readable" on public.post_crews for select to authenticated using (true);
-- 내 게시물을, 내가 속한 크루에만 올릴 수 있다
create policy "tag own post to my crews" on public.post_crews for insert to authenticated with check (
  exists (select 1 from public.posts p where p.id = post_id and p.user_id = auth.uid())
  and exists (select 1 from public.crew_members m where m.crew_id = post_crews.crew_id and m.user_id = auth.uid())
);

create policy "reactions readable" on public.reactions for select to authenticated using (true);
create policy "react as self" on public.reactions for insert to authenticated with check (user_id = auth.uid());
create policy "unreact as self" on public.reactions for delete to authenticated using (user_id = auth.uid());

-- 피드: 게시물 + 작성자 + 리액션 수 + 내가 누른 리액션
create view public.feed with (security_invoker = true) as
select
  p.*,
  pr.nickname,
  pr.palette,
  (select count(*) from public.reactions r where r.post_id = p.id and r.kind = 'fire')::int as fire,
  (select count(*) from public.reactions r where r.post_id = p.id and r.kind = 'muscle')::int as muscle,
  (select count(*) from public.reactions r where r.post_id = p.id and r.kind = 'clap')::int as clap,
  coalesce((select array_agg(r.kind) from public.reactions r where r.post_id = p.id and r.user_id = auth.uid()), '{}') as mine,
  coalesce((select array_agg(pc.crew_id) from public.post_crews pc where pc.post_id = p.id), '{}') as crew_ids
from public.posts p
join public.profiles pr on pr.id = p.user_id;

-- 크루 목록 + 멤버 수 + 내가 가입했는지
create view public.crew_list with (security_invoker = true) as
select
  c.*,
  (select count(*) from public.crew_members m where m.crew_id = c.id)::int as members,
  exists (select 1 from public.crew_members m where m.crew_id = c.id and m.user_id = auth.uid()) as joined
from public.crews c;

-- 크루 이번 주(월~일, 한국 시간) 출석 랭킹. 공유하지 않은 출석도 '횟수'로만 집계한다.
create function public.crew_week_ranking(cid uuid)
returns table (user_id uuid, nickname text, palette smallint, days int, today_at timestamptz, today_method text)
language sql stable security definer set search_path = public as $$
  with wk as (
    select date_trunc('week', (now() at time zone 'Asia/Seoul'))::date as start
  )
  select m.user_id, p.nickname, p.palette,
    (select count(*)::int from public.checkins c, wk where c.user_id = m.user_id and c.local_date >= wk.start),
    (select c.created_at from public.checkins c where c.user_id = m.user_id and c.local_date = (now() at time zone 'Asia/Seoul')::date),
    (select c.method from public.checkins c where c.user_id = m.user_id and c.local_date = (now() at time zone 'Asia/Seoul')::date)
  from public.crew_members m
  join public.profiles p on p.id = m.user_id
  where m.crew_id = cid
    and exists (select 1 from public.crew_members me where me.crew_id = cid and me.user_id = auth.uid())
  order by 4 desc, 5 asc nulls last
$$;

grant execute on function public.crew_week_ranking(uuid) to authenticated;
grant execute on function public.checkin_streak(uuid) to authenticated;

-- ───────────────────────────── 실시간: 크루원 출석 알림
alter publication supabase_realtime add table public.checkins;

-- ───────────────────────────── 사진 저장소 (출석 사진, 공개 읽기 / 본인 폴더에만 쓰기)
insert into storage.buckets (id, name, public) values ('photos', 'photos', true) on conflict (id) do nothing;

create policy "upload to own folder" on storage.objects for insert to authenticated
  with check (bucket_id = 'photos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "delete own photos" on storage.objects for delete to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = auth.uid()::text);
