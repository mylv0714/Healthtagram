-- 눈바디·체중 기록 백업
-- 몸 사진은 민감 정보라 '본인만 읽을 수 있는' 비공개 저장소(body)에 둔다.
-- 피드에 공유할 때만 사용자가 고른 사진을 공개 저장소(photos)로 따로 올린다.

create table public.body_logs (
  user_id uuid not null references public.profiles (id) on delete cascade default auth.uid(),
  id text not null,
  day date not null,
  data jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, id)
);

alter table public.body_logs enable row level security;
create policy "own body logs" on public.body_logs for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

insert into storage.buckets (id, name, public) values ('body', 'body', false) on conflict (id) do nothing;

create policy "read own body photos" on storage.objects for select to authenticated
  using (bucket_id = 'body' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "upload own body photos" on storage.objects for insert to authenticated
  with check (bucket_id = 'body' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "replace own body photos" on storage.objects for update to authenticated
  using (bucket_id = 'body' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "delete own body photos" on storage.objects for delete to authenticated
  using (bucket_id = 'body' and (storage.foldername(name))[1] = (select auth.uid())::text);
