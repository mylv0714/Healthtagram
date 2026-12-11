-- 크루원 콕 찌르기: 같은 크루, 오늘 아직 출석 안 한 사람에게, 하루 한 번
alter table public.notifications drop constraint notifications_kind_check;
alter table public.notifications add constraint notifications_kind_check
  check (kind in ('comment', 'reaction', 'follow', 'meetup_join', 'meetup_new', 'nudge'));

create function public.nudge(target uuid) returns void
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid();
begin
  if me is null or target = me then raise exception 'nudge_invalid'; end if;
  if not exists (
    select 1 from public.crew_members a join public.crew_members b on a.crew_id = b.crew_id
    where a.user_id = me and b.user_id = target
  ) then raise exception 'nudge_not_crew'; end if;
  if exists (
    select 1 from public.checkins c where c.user_id = target and c.local_date = (now() at time zone 'Asia/Seoul')::date
  ) then raise exception 'nudge_already_checked_in'; end if;
  if exists (
    select 1 from public.notifications n
    where n.user_id = target and n.actor = me and n.kind = 'nudge'
      and (n.created_at at time zone 'Asia/Seoul')::date = (now() at time zone 'Asia/Seoul')::date
  ) then raise exception 'nudge_already_sent'; end if;
  insert into public.notifications (user_id, actor, kind, body) values (target, me, 'nudge', '오늘 운동 가요!');
end $$;
revoke execute on function public.nudge(uuid) from public, anon;
grant execute on function public.nudge(uuid) to authenticated;
