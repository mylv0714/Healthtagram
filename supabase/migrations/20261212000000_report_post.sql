-- 주간 리포트 카드를 피드에 공유할 수 있게 게시물 종류 추가
alter table public.posts drop constraint posts_type_check;
alter table public.posts add constraint posts_type_check check (type in ('workout', 'checkin', 'body', 'free', 'report'));
