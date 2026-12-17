# 배포본(prod) 만들기 — D-025
#
# 왜 Docker인가: 이 PC의 Windows "스마트 앱 컨트롤"이 배포본용 Flutter 도구(gen_snapshot.exe)를
# 막는다. Windows 보안을 끄지 않으려고 Docker 안의 리눅스에서 만든다 (대표 결정 2026-12-16).
# 개발용(flutter run, 테스트 앱)은 그 도구를 안 써서 Windows에서 그대로 된다.
#
# 쓰는 법 (저장소 맨 위 폴더에서):
#   powershell -ExecutionPolicy Bypass -File scripts\build-release.ps1
# 결과: build\release\LangStudyTool-<버전>.apk  (서명 키: <사용자 폴더>\keys, 저장소 밖)
#
# - 저장소는 읽기 전용으로 넣고 상자 안에 복사해서 만든다 — Windows용 build·.dart_tool·
#   local.properties(Flutter 위치가 C:\ 경로)와 섞이지 않게.
# - 내려받은 것(Gradle·패키지·Flutter 판 바꾼 것·안드로이드 NDK 등)은 Docker 볼륨
#   (lst-gradle, lst-pub, lst-flutter, lst-android)에 남겨 두 번째부터 빨라진다.
#   처음 쓰면 Docker가 상자 안의 Flutter·안드로이드 도구를 볼륨에 복사해 둔다.

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$keys = Join-Path $HOME 'keys'
$out = Join-Path $repo 'build\release'
$image = 'ghcr.io/cirruslabs/flutter:stable'
# Windows PC의 Flutter와 같은 판으로 맞춘다 (다르면 상자 안에서 그 판으로 바꿈)
$flutterVersion = '3.50.2'

if (-not (Test-Path (Join-Path $keys 'key.properties'))) {
    throw "서명 키가 없습니다: $keys\key.properties (keys 폴더 백업을 이 자리에 복사하세요)"
}
New-Item -ItemType Directory -Force $out | Out-Null


docker run --rm `
    -v "${repo}:/src:ro" `
    -v "${keys}:/root/keys:ro" `
    -v "${out}:/out" `
    -v lst-gradle:/root/.gradle `
    -v lst-pub:/root/.pub-cache `
    -v lst-flutter:/sdks/flutter `
    -v lst-android:/opt/android-sdk-linux `
    $image bash /src/scripts/build-release-inside.sh $flutterVersion
if ($LASTEXITCODE -ne 0) { throw "배포본 만들기 실패 (위 기록 참고)" }
