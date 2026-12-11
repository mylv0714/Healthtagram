-- 크루 대항전: 주간(월~일, 한국 시간) 크루원 1인당 평균 출석일로 순위
-- 멤버 수가 달라도 공정하게 비교하려고 '합계'가 아닌 '1인당 평균'을 쓴다. 2명 이상 크루만 순위에 든다.
-- 출석 기록은 본인/공유분만 읽을 수 있으므로, 크루별 숫자만 돌려주는 함수로 집계한다.
create function public.crew_league(week_offset int default 0)
returns table (crew_id uuid, name text, emblem text, palette smallint, members int, days int, avg_days numeric)
language sql stable security definer set search_path = public as $$
  with wk as (
    select (date_trunc('week', (now() at time zone 'Asia/Seoul'))::date - 7 * greatest(week_offset, 0)) as start
  )
  select c.id, c.name, c.emblem, c.palette,
    (select count(*)::int from public.crew_members m where m.crew_id = c.id) as members,
    (select count(*)::int from public.checkins ch, wk
      where ch.user_id in (select m.user_id from public.crew_members m where m.crew_id = c.id)
        and ch.local_date >= wk.start and ch.local_date < wk.start + 7) as days,
    round(
      (select count(*) from public.checkins ch, wk
        where ch.user_id in (select m.user_id from public.crew_members m where m.crew_id = c.id)
          and ch.local_date >= wk.start and ch.local_date < wk.start + 7)::numeric
      / nullif((select count(*) from public.crew_members m where m.crew_id = c.id), 0), 2) as avg_days
  from public.crews c
  where (select count(*) from public.crew_members m where m.crew_id = c.id) >= 2
  order by avg_days desc nulls last, days desc, c.created_at
  limit 50
$$;
revoke execute on function public.crew_league(int) from public, anon;
grant execute on function public.crew_league(int) to authenticated;
