-- 공개 저장소(photos)에서 내 파일 삭제가 실제로 되도록:
-- 저장소 삭제 API 는 먼저 대상 파일을 조회하므로, 내 폴더에 대한 조회 권한이 필요하다.
-- (공개 URL 로 보는 것은 원래 가능, 남의 폴더 목록 조회는 계속 막힘)
create policy "read own photos" on storage.objects for select to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
