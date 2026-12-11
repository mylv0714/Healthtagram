# Healthtagram

보이스 코치가 반복 횟수를 세 주는 헬스 기록 앱 + 친구·크루 커뮤니티 (Android, Flutter).
기획과 진행 현황은 [기획서.md](기획서.md).

## 빌드
- 개발: `flutter run`
- 배포용 APK: `bash tool/build_release.sh` → 휴대폰에는 `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` 설치
  - 정식 서명 키는 `android/key.properties` (저장소에 올리지 않음). 없으면 디버그 키로 서명된다.

## 서버
- Supabase 스키마·보안 정책: `supabase/migrations/` (`npx supabase db push --remote`)

## 코치 목소리
- `tool/voicegen.py` 로 문구 클립 생성 (새 문구는 목록 끝에만 추가)
