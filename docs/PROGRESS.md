# 진행 상황

> **매 작업이 끝날 때마다 갱신합니다.** 새로 합류한 사람은 이 파일부터 읽으면 현재 상태를 알 수 있습니다.
> 마지막 갱신: 2026-12-11 (개발 PC 준비 완료)

---

## ✅ 완료

- **2026-12-11 결정 4가지** (대표 결정)
  - 화면 방향 가로·세로 둘 다, 이동 간격 하나로, 반복 중 구간 밖 이동해도 반복 유지 (D-011).
  - 제스처: 더블 탭도 버튼과 같은 정확 이동으로 넣음, 밀기는 없음 (D-008 변경). 기능 F4-7 추가, CLAUDE.md 7장 3번 규칙 수정.

- **2026-12-11 개발 PC 준비** — `flutter doctor`에서 Android toolchain 통과
  - Flutter 3.50.2, Android Studio, Android SDK(`C:\Android\Sdk`, 가상 폰 포함), 명령줄 도구, JDK 25(Android Studio 안), VS Code 확장.
  - 프로젝트 폴더를 `C:\dev\sosodori_LangStudyTool`로 바꿈 (띄어쓰기 제거 — 빌드 도구 오류 예방). GitHub 연결은 그대로.

- **2026-12-10 GitHub 저장소 연결** (대표 결정, D-010)
  - 개인 계정 비공개 레포 `JaehyukSo-MSCT/sosodori_LangStudyTool`에 `dev` 브랜치로 첫 커밋(문서 전체 + `.gitignore`).
  - CLAUDE.md 4장 Git 규칙 확정, 미정 U-005 해결.

- **2026-12-08 문서 구축** (대표 요청 — SPI 문서 체계 참고, D-009)
  - CLAUDE.md(작업 규칙), README.md(요약판), docs/REQUIREMENTS·DECISIONS·FEATURES·UIUX·ARCHITECTURE·PROGRESS·TEST_CHECKLIST.
  - 결정: Flutter(D-001), media_kit/mpv(D-002), 안드로이드 먼저(D-003), 정확 이동 + 목표 누적(D-004), 자막 SMI 우선·모든 형식(D-005), 속도 5가지(D-006), 싱크·구간 반복 방식(D-007), 제스처 이동 없음(D-008 제안).

## 🔄 진행 중

- **시험용 폰 준비** (대표) — 준비되면 개발자 모드·USB 디버깅 켜고 연결

## ⏭ 다음 할 일

1. 대표 확인: DECISIONS.md 남은 미정 사항(U-001~U-004, U-009), UIUX.md·SCREENS.md의 ❓ 항목
2. F1 앱 뼈대 — 폰 없이도 가상 폰(에뮬레이터)으로 먼저 시작 가능
3. 시험용 폰 연결 → **F4 정확 이동을 가장 먼저 검증** (이 앱의 핵심이자 가장 큰 기술 위험)

## 📌 기억할 사항

- 요구 원문의 "앞으로 1회 … 1초**전**"은 "1초 **후**"의 오타 — 대표 확인 완료 (2026-12-08).
- 1단계에서 "정확 이동이 모든 형식에서 되는지"를 먼저 시험하고, 안 되면 엔진 결정(D-002)을 다시 본다.
- `flutter config`(SDK·JDK 위치)는 사용자 설정 폴더(`%APPDATA%`)에 저장된다. Claude 앱 안에서 실행하면 그 앱 안에서만 보이므로, **PC 설정은 대표의 PowerShell에서 직접** 해야 한다 (2026-12-11 확인).
- `flutter doctor --android-licenses`는 최신 도구에서 "필요 없음"으로 나온다 — 라이선스는 Android Studio 마법사에서 동의한 것으로 충분.
