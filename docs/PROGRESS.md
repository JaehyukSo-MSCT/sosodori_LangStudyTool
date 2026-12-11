# 진행 상황

> **매 작업이 끝날 때마다 갱신합니다.** 새로 합류한 사람은 이 파일부터 읽으면 현재 상태를 알 수 있습니다.
> 마지막 갱신: 2026-12-11 (개발 환경 설치 중)

---

## ✅ 완료

- **2026-12-10 GitHub 저장소 연결** (대표 결정, D-010)
  - 개인 계정 비공개 레포 `JaehyukSo-MSCT/sosodori_LangStudyTool`에 `dev` 브랜치로 첫 커밋(문서 전체 + `.gitignore`).
  - CLAUDE.md 4장 Git 규칙 확정, 미정 U-005 해결.

- **2026-12-08 문서 구축** (대표 요청 — SPI 문서 체계 참고, D-009)
  - CLAUDE.md(작업 규칙), README.md(요약판), docs/REQUIREMENTS·DECISIONS·FEATURES·UIUX·ARCHITECTURE·PROGRESS·TEST_CHECKLIST.
  - 결정: Flutter(D-001), media_kit/mpv(D-002), 안드로이드 먼저(D-003), 정확 이동 + 목표 누적(D-004), 자막 SMI 우선·모든 형식(D-005), 속도 5가지(D-006), 싱크·구간 반복 방식(D-007), 제스처 이동 없음(D-008 제안).

## 🔄 진행 중

- **개발 환경 설치** — 완료: Flutter 3.50.2, Android Studio, Android SDK(`C:\Android\Sdk`, 가상 폰 포함), JDK 25 연결, VS Code 확장. 남음: 명령줄 도구(cmdline-tools)·라이선스 동의(대표 직접), 시험용 폰(대표가 따로 준비 중), `flutter doctor` 통과

## ⏭ 다음 할 일

1. 대표 확인: DECISIONS.md 미정 사항(U-001~U-004, U-006~U-010), UIUX.md의 ❓ 항목
2. 개발 환경 마무리 — Android SDK·라이선스 → `flutter doctor` → 시험용 폰 준비되면 연결
3. F1 앱 뼈대 → **F4 정확 이동을 가장 먼저 검증** (이 앱의 핵심이자 가장 큰 기술 위험)

## 📌 기억할 사항

- 요구 원문의 "앞으로 1회 … 1초**전**"은 "1초 **후**"의 오타 — 대표 확인 완료 (2026-12-08).
- 1단계에서 "정확 이동이 모든 형식에서 되는지"를 먼저 시험하고, 안 되면 엔진 결정(D-002)을 다시 본다.
