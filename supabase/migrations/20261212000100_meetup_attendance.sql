-- 번개 ↔ 출석 연동: 번개 시간(시작 1시간 전 ~ 3시간 후)에 출석 인증하면 참석으로 표시
alter table public.meetup_members add column attended_at timestamptz;

-- 출석 인증이 들어오면 그 시간대 번개의 참석 처리
create function public.meetup_mark_attendance() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update public.meetup_members mm set attended_at = new.created_at
  from public.meetups m
  where mm.meetup_id = m.id and mm.user_id = new.user_id and mm.attended_at is null
    and new.created_at between m.starts_at - interval '1 hour' and m.starts_at + interval '3 hours';
  return new;
end $$;
create trigger meetup_mark_attendance after insert on public.checkins for each row execute function public.meetup_mark_attendance();
revoke execute on function public.meetup_mark_attendance() from public, anon, authenticated;

-- 참여할 때: 사용자가 참석 시각을 직접 넣을 수 없게 하고, 이미 그 시간대에 출석했다면 바로 참석 처리
create or replace function public.meetup_join_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare m public.meetups;
begin
  select * into m from public.meetups where id = new.meetup_id for update;
  new.attended_at := (
    select min(c.created_at) from public.checkins c
    where c.user_id = new.user_id
      and c.created_at between m.starts_at - interval '1 hour' and m.starts_at + interval '3 hours'
  );
  if m.host = new.user_id then return new; end if;
  if m.starts_at < now() then raise exception 'meetup_started'; end if;
  if (select count(*) from public.meetup_members where meetup_id = new.meetup_id) >= m.capacity then
    raise exception 'meetup_full';
  end if;
  return new;
end $$;

-- 목록에 참석 인원 추가 (열은 끝에)
create or replace view public.meetup_list with (security_invoker = true) as
select
  m.*,
  hp.nickname as host_nickname,
  hp.palette as host_palette,
  c.name as crew_name,
  c.emblem as crew_emblem,
  (select count(*) from public.meetup_members mm where mm.meetup_id = m.id)::int as joined_count,
  exists (select 1 from public.meetup_members mm where mm.meetup_id = m.id and mm.user_id = auth.uid()) as joined,
  (select count(*) from public.meetup_members mm where mm.meetup_id = m.id and mm.attended_at is not null)::int as attended_count
from public.meetups m
join public.profiles hp on hp.id = m.host
left join public.crews c on c.id = m.crew_id;

-- 한 사람의 번개 참석률 (끝난 번개만, 숫자만 공개)
create function public.meetup_attendance(uid uuid) returns table (joined int, attended int)
language sql stable security definer set search_path = public as $$
  select count(*)::int, count(mm.attended_at)::int
  from public.meetup_members mm join public.meetups m on m.id = mm.meetup_id
  where mm.user_id = uid and m.starts_at + interval '3 hours' < now()
$$;
revoke execute on function public.meetup_attendance(uuid) from public, anon;
grant execute on function public.meetup_attendance(uuid) to authenticated;
