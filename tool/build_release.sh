#!/usr/bin/env bash
# 배포용 APK 빌드: 기기 종류(ABI)별로 나눠 용량을 줄인다 (하나로 묶으면 약 73MB → 휴대폰용 arm64 약 32MB)
# - 요즘 휴대폰은 app-arm64-v8a-release.apk 를 설치하면 된다
# - 코드 난독화, 디버그 심볼은 build/symbols 에 따로 저장 (오류 추적이 필요할 때 사용)
set -euo pipefail
cd "$(dirname "$0")/.."
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols
ls -lh build/app/outputs/flutter-apk/app-*-release.apk
