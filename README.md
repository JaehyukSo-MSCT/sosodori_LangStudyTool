# LangStudyTool — 어학 공부용 영상 재생 앱

> 되감기·앞으로가 **정해진 초만큼 정확히** 움직이는 공부용 영화 재생기. 안드로이드 먼저, 그다음 아이폰.
> 마지막 갱신: 2026-12-10 (개인 GitHub 저장소 연결)

---

## 진행 현황

| 단계 | 내용 | 항목 | 완료 | 상태 |
|---|---|---|---|---|
| 0 | 문서 구축 | — | — | ✅ 완료 |
| 1 | 안드로이드 기본 (뼈대·영상 열기·재생·**정확 이동**) | 22 | 0 | ⏳ 다음 |
| 2 | 공부 기능 (자막·싱크·구간 반복·속도) | 30 | 0 | ⬜ |
| 3 | 편의 (이어 보기·설정 저장) | 6 | 0 | ⬜ |
| 4 | 아이폰 | 6 | 0 | ⬜ |

체크박스 전체는 [docs/FEATURES.md](docs/FEATURES.md) (기능 정의서).

## 주요 결정

| 번호 | 결정 |
|---|---|
| D-001 | Flutter 네이티브 앱 (웹은 아이폰에서 AVI 불가) |
| D-002 | 재생 엔진 media_kit (mpv + FFmpeg) — 거의 모든 형식·정확 탐색 |
| D-003 | 안드로이드 먼저 → 아이폰 |
| D-004 | 되감기·앞으로 = 정확 탐색, 1~10초, 연속 누름은 목표 위치 누적 |
| D-005 | 자막 SMI 우선 + SRT·ASS·VTT 등 모든 형식, EUC-KR 자동 처리 |
| D-006 | 속도 1 · 1.5 · 2 · 2.5 · 3배, 목소리 높이 유지 |
| D-007 | 자막 싱크 ±0.1/±1초·직접 입력 · 구간 반복 A-B(재생 중 지정 + 시간 입력) |
| D-010 | 개인 GitHub 비공개 레포, `dev`에서 작업 → `stg` → `prod` (`main` 안 씀) |

미정 사항과 이유 전체: [docs/DECISIONS.md](docs/DECISIONS.md)

## 문서

| 파일 | 내용 |
|---|---|
| [CLAUDE.md](CLAUDE.md) | 작업 규칙 (매 작업 시작 시 먼저 읽음) |
| [docs/REQUIREMENTS.md](docs/REQUIREMENTS.md) | 요구사항 원문 + 정리 |
| [docs/DECISIONS.md](docs/DECISIONS.md) | 결정·미정 사항 |
| [docs/FEATURES.md](docs/FEATURES.md) | 기능 정의서 (체크박스 + 완료 기준) |
| [docs/UIUX.md](docs/UIUX.md) | 공통 UI/UX 규칙 |
| [docs/SCREENS.md](docs/SCREENS.md) | 화면 설명 (화면별 배치·기능·사용법) |
| [docs/TERMS.md](docs/TERMS.md) | 용어 정리 |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | 앱 구조 |
| [docs/PROGRESS.md](docs/PROGRESS.md) | 진행 상황 |
| [docs/TEST_CHECKLIST.md](docs/TEST_CHECKLIST.md) | 대표 실기기 테스트 목록 |
