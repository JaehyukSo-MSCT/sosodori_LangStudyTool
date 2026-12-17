#!/usr/bin/env bash
# Docker 빌드 상자 안에서 도는 부분 — scripts/build-release.ps1이 부른다 (D-025).
# 따로 파일로 둔 이유: Windows PowerShell 5.1은 여러 줄·따옴표가 든 명령을 docker에 넘길 때
# 따옴표를 깨뜨린다 (실제로 겪음). 이 파일은 줄 끝이 LF여야 한다 (.gitattributes).
#
# 인자: $1 = 맞출 Flutter 판 (Windows PC와 같게)
set -euo pipefail
want="$1"

# 1. Flutter 판 맞추기 — 상자의 stable이 PC와 다르면 그 판으로 바꾼다.
cd "$FLUTTER_ROOT"
have="$(flutter --version | head -1 | awk '{print $2}')"
if [ "$have" != "$want" ]; then
  echo "Flutter $have -> $want 로 맞춤"
  git fetch --depth 1 origin tag "$want"
  git checkout -q "$want"
  flutter --version >/dev/null
fi

# 2. 저장소 복사 — Windows용 build·.dart_tool·local.properties(C:\ 경로)와 섞이지 않게.
mkdir -p /work
cd /src
tar --exclude=./build --exclude=./.dart_tool --exclude=./android/.gradle \
    --exclude=./android/local.properties --exclude=./.git -cf - . | tar -xf - -C /work
cd /work

# 3. 배포본 만들기 (서명 키: /root/keys = 대표 PC의 <사용자 폴더>\keys)
flutter --version | head -1
flutter pub get
flutter build apk --release

ver="$(grep '^version:' pubspec.yaml | awk '{print $2}' | tr -d '\r')"  # pubspec이 Windows 줄 끝(CRLF)이면 \r이 이름에 섞임
cp build/app/outputs/flutter-apk/app-release.apk "/out/LangStudyTool-$ver.apk"
echo "완료: build/release/LangStudyTool-$ver.apk"
