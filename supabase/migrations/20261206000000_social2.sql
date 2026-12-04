-- 댓글 · 번개 모임 · 알림함

-- ───────────────────────────── 댓글
create table public.comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade default auth.uid(),
  body text not null check (char_length(trim(body)) between 1 and 300),
  created_at timestamptz not null default now()
);
create index comments_post on public.comments (post_id, created_at);
create index comments_user on public.comments (user_id);

alter table public.comments enable row level security;
create policy "comments readable" on public.comments for select to authenticated using (true);
create policy "comment as self" on public.comments for insert to authenticated with check (user_id = (select auth.uid()));
-- 내 댓글, 또는 내 게시물에 달린 댓글은 지울 수 있다
create policy "delete own or on my post" on public.comments for delete to authenticated using (
  user_id = (select auth.uid())
  or exists (select 1 from public.posts p where p.id = post_id and p.user_id = (select auth.uid()))
);

-- 피드에 댓글 수 추가 (열은 끝에만 추가할 수 있다)
create or replace view public.feed with (security_invoker = true) as
select
  p.*,
  pr.nickname,
  pr.palette,
  (select count(*) from public.reactions r where r.post_id = p.id and r.kind = 'fire')::int as fire,
  (select count(*) from public.reactions r where r.post_id = p.id and r.kind = 'muscle')::int as muscle,
  (select count(*) from public.reactions r where r.post_id = p.id and r.kind = 'clap')::int as clap,
  coalesce((select array_agg(r.kind) from public.reactions r where r.post_id = p.id and r.user_id = auth.uid()), '{}') as mine,
  coalesce((select array_agg(pc.crew_id) from public.post_crews pc where pc.post_id = p.id), '{}') as crew_ids,
  (select count(*) from public.comments c where c.post_id = p.id)::int as comments
from public.posts p
join public.profiles pr on pr.id = p.user_id;

-- ───────────────────────────── 번개 모임
-- crew_id 가 있으면 그 크루원만 보고 참여, 없으면 모두에게 공개
create table public.meetups (
  id uuid primary key default gen_random_uuid(),
  crew_id uuid references public.crews (id) on delete cascade,
  host uuid not null references public.profiles (id) on delete cascade default auth.uid(),
  title text not null check (char_length(trim(title)) between 1 and 40),
  place text not null check (char_length(trim(place)) between 1 and 60),
  starts_at timestamptz not null,
  capacity int not null default 6 check (capacity between 2 and 50),
  note text not null default '' check (char_length(note) <= 200),
  created_at timestamptz not null default now()
);
create index meetups_starts on public.meetups (starts_at);
create index meetups_crew on public.meetups (crew_id);
create index meetups_host on public.meetups (host);

create table public.meetup_members (
  meetup_id uuid not null references public.meetups (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade default auth.uid(),
  joined_at timestamptz not null default now(),
  primary key (meetup_id, user_id)
);
create index meetup_members_user on public.meetup_members (user_id);

alter table public.meetups enable row level security;
alter table public.meetup_members enable row level security;

create function public.is_crew_member(cid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.crew_members m where m.crew_id = cid and m.user_id = auth.uid())
$$;
revoke execute on function public.is_crew_member(uuid) from public, anon;
grant execute on function public.is_crew_member(uuid) to authenticated;

create policy "meetups visible" on public.meetups for select to authenticated
  using (crew_id is null or public.is_crew_member(crew_id));
create policy "host creates meetup" on public.meetups for insert to authenticated
  with check (host = (select auth.uid()) and (crew_id is null or public.is_crew_member(crew_id)));
create policy "host edits meetup" on public.meetups for update to authenticated
  using (host = (select auth.uid())) with check (host = (select auth.uid()));
create policy "host cancels meetup" on public.meetups for delete to authenticated
  using (host = (select auth.uid()));

create policy "meetup members visible" on public.meetup_members for select to authenticated
  using (exists (select 1 from public.meetups m where m.id = meetup_id));
create policy "join meetup as self" on public.meetup_members for insert to authenticated
  with check (user_id = (select auth.uid()) and exists (select 1 from public.meetups m where m.id = meetup_id));
create policy "leave meetup as self" on public.meetup_members for delete to authenticated
  using (user_id = (select auth.uid()));

-- 만들 때: 지난 시각 금지(5분 여유), 30일 이내. 방장은 자동 참여.
create function public.meetups_guard() returns trigger
language plpgsql set search_path = public as $$
begin
  if tg_op = 'INSERT' or new.starts_at <> old.starts_at then
    if new.starts_at < now() - interval '5 minutes' then raise exception 'meetup_past'; end if;
    if new.starts_at > now() + interval '30 days' then raise exception 'meetup_too_far'; end if;
  end if;
  if tg_op = 'UPDATE' then
    new.host := old.host;
    new.crew_id := old.crew_id;
    new.created_at := old.created_at;
  end if;
  return new;
end $$;
create trigger meetups_guard before insert or update on public.meetups for each row execute function public.meetups_guard();

create function public.meetup_host_join() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.meetup_members (meetup_id, user_id) values (new.id, new.host) on conflict do nothing;
  return new;
end $$;
create trigger meetup_host_join after insert on public.meetups for each row execute function public.meetup_host_join();

-- 참여할 때: 정원·이미 시작한 모임 확인 (동시에 눌러도 정원을 넘지 않게 모임 행을 잠근다)
create function public.meetup_join_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare m public.meetups;
begin
  select * into m from public.meetups where id = new.meetup_id for update;
  if m.host = new.user_id then return new; end if;
  if m.starts_at < now() then raise exception 'meetup_started'; end if;
  if (select count(*) from public.meetup_members where meetup_id = new.meetup_id) >= m.capacity then
    raise exception 'meetup_full';
  end if;
  return new;
end $$;
create trigger meetup_join_guard before insert on public.meetup_members for each row execute function public.meetup_join_guard();

-- 정원보다 적게 줄이지 못하게
create function public.meetup_capacity_guard() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.capacity < (select count(*) from public.meetup_members where meetup_id = new.id) then
    raise exception 'meetup_capacity_below_members';
  end if;
  return new;
end $$;
create trigger meetup_capacity_guard before update of capacity on public.meetups for each row execute function public.meetup_capacity_guard();

create view public.meetup_list with (security_invoker = true) as
select
  m.*,
  hp.nickname as host_nickname,
  hp.palette as host_palette,
  c.name as crew_name,
  c.emblem as crew_emblem,
  (select count(*) from public.meetup_members mm where mm.meetup_id = m.id)::int as joined_count,
  exists (select 1 from public.meetup_members mm where mm.meetup_id = m.id and mm.user_id = auth.uid()) as joined
from public.meetups m
join public.profiles hp on hp.id = m.host
left join public.crews c on c.id = m.crew_id;

-- ───────────────────────────── 알림함
create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade, -- 받는 사람
  actor uuid references public.profiles (id) on delete cascade,
  kind text not null check (kind in ('comment', 'reaction', 'follow', 'meetup_join', 'meetup_new')),
  post_id uuid references public.posts (id) on delete cascade,
  meetup_id uuid references public.meetups (id) on delete cascade,
  body text not null default '',
  read boolean not null default false,
  created_at timestamptz not null default now()
);
create index notifications_user on public.notifications (user_id, created_at desc);
create index notifications_actor on public.notifications (actor);
create index notifications_post on public.notifications (post_id);
create index notifications_meetup on public.notifications (meetup_id);

alter table public.notifications enable row level security;
create policy "own notifications" on public.notifications for select to authenticated using (user_id = (select auth.uid()));
create policy "mark own read" on public.notifications for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "clear own" on public.notifications for delete to authenticated using (user_id = (select auth.uid()));
-- 넣기는 아래 트리거만 (사용자가 직접 남에게 알림을 만들 수 없다)

create function public.notify_comment() returns trigger
language plpgsql security definer set search_path = public as $$
declare owner uuid;
begin
  select user_id into owner from public.posts where id = new.post_id;
  if owner is not null and owner <> new.user_id then
    insert into public.notifications (user_id, actor, kind, post_id, body) values (owner, new.user_id, 'comment', new.post_id, left(new.body, 80));
  end if;
  return new;
end $$;
create trigger notify_comment after insert on public.comments for each row execute function public.notify_comment();

-- 리액션은 같은 사람·같은 게시물이면 하루에 한 번만 알림
create function public.notify_reaction() returns trigger
language plpgsql security definer set search_path = public as $$
declare owner uuid;
begin
  select user_id into owner from public.posts where id = new.post_id;
  if owner is not null and owner <> new.user_id and not exists (
    select 1 from public.notifications n
    where n.user_id = owner and n.actor = new.user_id and n.post_id = new.post_id and n.kind = 'reaction'
      and n.created_at > now() - interval '1 day'
  ) then
    insert into public.notifications (user_id, actor, kind, post_id, body) values (owner, new.user_id, 'reaction', new.post_id, new.kind);
  end if;
  return new;
end $$;
create trigger notify_reaction after insert on public.reactions for each row execute function public.notify_reaction();

create function public.notify_follow() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if not exists (
    select 1 from public.notifications n
    where n.user_id = new.followee and n.actor = new.follower and n.kind = 'follow' and n.created_at > now() - interval '1 day'
  ) then
    insert into public.notifications (user_id, actor, kind) values (new.followee, new.follower, 'follow');
  end if;
  return new;
end $$;
create trigger notify_follow after insert on public.follows for each row execute function public.notify_follow();

create function public.notify_meetup_join() returns trigger
language plpgsql security definer set search_path = public as $$
declare m public.meetups;
begin
  select * into m from public.meetups where id = new.meetup_id;
  if m.host <> new.user_id then
    insert into public.notifications (user_id, actor, kind, meetup_id, body) values (m.host, new.user_id, 'meetup_join', m.id, m.title);
  end if;
  return new;
end $$;
create trigger notify_meetup_join after insert on public.meetup_members for each row execute function public.notify_meetup_join();

-- 크루 번개가 열리면 크루원 모두에게
create function public.notify_meetup_new() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.crew_id is not null then
    insert into public.notifications (user_id, actor, kind, meetup_id, body)
    select cm.user_id, new.host, 'meetup_new', new.id, new.title
    from public.crew_members cm where cm.crew_id = new.crew_id and cm.user_id <> new.host;
  end if;
  return new;
end $$;
create trigger notify_meetup_new after insert on public.meetups for each row execute function public.notify_meetup_new();

-- 트리거 전용 함수는 API 로 호출 불가
revoke execute on function public.meetups_guard() from public, anon, authenticated;
revoke execute on function public.meetup_host_join() from public, anon, authenticated;
revoke execute on function public.meetup_join_guard() from public, anon, authenticated;
revoke execute on function public.meetup_capacity_guard() from public, anon, authenticated;
revoke execute on function public.notify_comment() from public, anon, authenticated;
revoke execute on function public.notify_reaction() from public, anon, authenticated;
revoke execute on function public.notify_follow() from public, anon, authenticated;
revoke execute on function public.notify_meetup_join() from public, anon, authenticated;
revoke execute on function public.notify_meetup_new() from public, anon, authenticated;

-- 실시간: 내 알림 (RLS 로 본인 것만 전달됨)
alter publication supabase_realtime add table public.notifications;
