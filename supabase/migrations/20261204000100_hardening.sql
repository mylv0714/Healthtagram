-- 보안 점검(advisors) 반영
-- 1) 트리거 전용 함수는 API 로 호출할 수 없게, 로그인 전용 함수는 anon 에서 막는다
revoke execute on function public.checkins_guard() from public, anon, authenticated;
revoke execute on function public.crew_owner_join() from public, anon, authenticated;
revoke execute on function public.checkin_streak(uuid) from public, anon;
revoke execute on function public.crew_week_ranking(uuid) from public, anon;
grant execute on function public.checkin_streak(uuid) to authenticated;
grant execute on function public.crew_week_ranking(uuid) to authenticated;
-- nickname_available 은 가입 전에 쓰므로 anon 허용 (존재 여부만 반환)

-- 2) RLS 에서 auth.uid() 를 행마다 다시 계산하지 않도록 (select auth.uid())
alter policy "insert own profile" on public.profiles with check (id = (select auth.uid()));
alter policy "update own profile" on public.profiles using (id = (select auth.uid())) with check (id = (select auth.uid()));

alter policy "follow as self" on public.follows with check (follower = (select auth.uid()));
alter policy "unfollow as self" on public.follows using (follower = (select auth.uid()));

alter policy "create crew as owner" on public.crews with check (owner = (select auth.uid()));
alter policy "owner edits crew" on public.crews using (owner = (select auth.uid())) with check (owner = (select auth.uid()));
alter policy "owner deletes crew" on public.crews using (owner = (select auth.uid()));

alter policy "join as self" on public.crew_members with check (user_id = (select auth.uid()) and role = 'member');
alter policy "leave as self" on public.crew_members using (user_id = (select auth.uid()));

alter policy "shared or own checkins readable" on public.checkins using (shared or user_id = (select auth.uid()));
alter policy "check in as self" on public.checkins with check (user_id = (select auth.uid()));
alter policy "share own checkin" on public.checkins using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

alter policy "post as self" on public.posts with check (user_id = (select auth.uid()));
alter policy "edit own post" on public.posts using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
alter policy "delete own post" on public.posts using (user_id = (select auth.uid()));

alter policy "tag own post to my crews" on public.post_crews with check (
  exists (select 1 from public.posts p where p.id = post_id and p.user_id = (select auth.uid()))
  and exists (select 1 from public.crew_members m where m.crew_id = post_crews.crew_id and m.user_id = (select auth.uid()))
);

alter policy "react as self" on public.reactions with check (user_id = (select auth.uid()));
alter policy "unreact as self" on public.reactions using (user_id = (select auth.uid()));

-- 출석 인증 리뷰 반영: 모의 위치로 보낸 GPS 인증은 서버에서도 거절할 수 있게 표시를 받는다
alter table public.checkins add column mocked boolean not null default false;

create or replace function public.checkins_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  g record;
  d double precision;
begin
  if tg_op = 'INSERT' then
    new.created_at := now();
    new.local_date := (now() at time zone 'Asia/Seoul')::date;
    if new.method = 'gps' then
      if new.mocked then
        raise exception 'mock_location' using errcode = 'P0001';
      end if;
      select gym_lat, gym_lng, gym_name into g from public.profiles where id = new.user_id;
      if g.gym_lat is null or new.lat is null or new.lng is null then
        raise exception 'gym_not_set' using errcode = 'P0001';
      end if;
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
    new.created_at := old.created_at;
    new.local_date := old.local_date;
    new.method := old.method;
    new.lat := old.lat;
    new.lng := old.lng;
    new.distance_m := old.distance_m;
    new.gym_name := old.gym_name;
    new.photo_path := old.photo_path;
    new.user_id := old.user_id;
    new.mocked := old.mocked;
  end if;
  return new;
end $$;

revoke execute on function public.checkins_guard() from public, anon, authenticated;
