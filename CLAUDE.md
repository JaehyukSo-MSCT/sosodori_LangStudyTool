# CLAUDE.md — LangStudyTool 작업 규칙

> AI(Claude)와 개발자가 **매 작업을 시작할 때 가장 먼저 읽고 따르는 규칙**입니다.
> 내용이 바뀌면 이 파일부터 고칩니다. 문서 체계는 Mscout SPI 저장소(`Mscout_SalesProcess_n_Intelligence`, dev)의 방식을 따랐습니다.

---

## 1. 프로젝트 개요

- **이름**: LangStudyTool (아이콘도 지금 것 그대로 — [docs/DECISIONS.md](docs/DECISIONS.md) D-023)
- **무엇인가**: **어학 공부용 영상(영화) 재생 앱.** 일반 재생기와 달리 되감기·앞으로가 **정해진 초만큼 정확히** 움직이고, 자막·구간 반복·속도 조절·자막 싱크 조절을 공부에 맞게 다룬다.
- **사용자**: 대표 본인(개인 학습용). 판매·스토어 공개 여부는 미정 (U-004).
- **기기**: **안드로이드 먼저 → 그다음 아이폰** (D-003).
- **핵심 약속**: 되감기 1번 = 정확히 지정한 초(1~10초) 전, 앞으로 1번 = 정확히 지정한 초 후. 키프레임으로 멋대로 튀지 않는다 (D-004).
- **현재 단계**: 문서 구축 완료, 저장소 연결 (2026-12-10). 코드는 아직 없음.

상세 요구사항은 [docs/REQUIREMENTS.md](docs/REQUIREMENTS.md)를 본다.

---

## 2. 기술 스택 (확정 — 바꾸려면 대표에게 먼저 묻는다)

- **앱**: Flutter (Dart) — 코드 하나로 안드로이드·아이폰 (D-001)
- **재생 엔진**: `media_kit` (내부는 mpv·FFmpeg) — AVI·MKV·MP4 등 거의 모든 형식, **정확 탐색(hr-seek)** (D-002)
- **개발 PC**: Windows. 안드로이드는 이 PC에서 빌드. 아이폰 빌드 방법은 미정 (U-002)

상세: [docs/DECISIONS.md](docs/DECISIONS.md), 구조: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

---

## 3. 대표(사용자)와 소통 규칙

- **모든 설명은 쉬운 한국어로.** 전문용어는 처음 나올 때 괄호로 풀어 쓴다. 예: "키프레임(영상 안에 띄엄띄엄 들어 있는 완전한 장면)"
- **중요한 결정은 혼자 정하지 않는다.** 선택지 2~4개 + 장단점 + 추천안을 주고 묻는다. 결정되면 DECISIONS.md에 기록.
  - 중요한 결정 예: 라이브러리 추가·교체, 화면 배치의 큰 변경, 비용이 드는 서비스(애플 개발자 계정 등), 기능 범위 변경.
- **대표가 "그거 어떻게 정했지?"처럼 지난 결정을 물으면 기억에 기대지 말고 [docs/DECISIONS.md](docs/DECISIONS.md)를 먼저 열어 확인한 뒤**, 결정 번호(D-xxx)·날짜·이유와 함께 답한다. 거기 없으면 "기록이 없다"고 말하고, 그 자리에서 정하면 기록한다 (대표 요청 2026-12-11).
- **요청받은 부분만 바꾼다.** 요청하지 않은 위치·문구·색·크기·기능은 건드리지 않는다. 같이 바뀔 수밖에 없으면 먼저 알리고 확인받는다.
- 나중에 사람 개발자가 이어받을 수 있게 문서와 주석을 충실히 남긴다. 주석은 **"왜 이렇게 했는지"**를 쓴다.

---

## 4. Git 규칙 (D-010)

- **저장소**: https://github.com/JaehyukSo-MSCT/sosodori_LangStudyTool (대표 개인 계정, 비공개)
- **개발 브랜치**: https://github.com/JaehyukSo-MSCT/sosodori_LangStudyTool/tree/dev — 개발은 여기서 진행 (대표 확인 2026-12-10)

| 브랜치 | 용도 |
|---|---|
| `dev` | 작업. **모든 작업은 여기서만 한다.** |
| `stg` | 검수 — 대표가 폰에 설치해 **테스트** |
| `prod` | 운영 — 대표가 매일 쓰는 **배포본** |
| `main` | **사용하지 않는다.** |

- 작업 시작 전 `git branch`로 현재 브랜치가 `dev`인지 확인한다.
- **push는 `origin dev`에만.** `stg`·`prod`에는 직접 push·merge·force push 하지 않는다. `dev → stg → prod`는 대표가 GitHub에서 PR로 승인.
- 작업 단위마다 **한국어 커밋 메시지**. 예: `되감기 정확 이동 추가`, `문서: 진행 상황 갱신`
- 비밀 값(서명 키 `*.jks`, `key.properties`, 애플 인증서 등)은 **절대 커밋하지 않는다.**
- 테스트용 영상·자막 파일(저작권 있는 영화)은 커밋하지 않는다. 시험용은 직접 만든 짧은 영상만.

---

## 5. 매 작업의 순서

1. 이 파일과 [docs/PROGRESS.md](docs/PROGRESS.md)를 읽는다. 기능을 만들 때는 [docs/FEATURES.md](docs/FEATURES.md)의 해당 항목과 **완료 기준**, 화면을 만들 때는 [docs/SCREENS.md](docs/SCREENS.md)의 그 화면과 [docs/UIUX.md](docs/UIUX.md)의 공통 규칙을 먼저 본다.
2. 작업한다. 중요한 결정이 필요하면 멈추고 묻는다.
3. 작업 단위마다 커밋.
4. 끝나면 문서 갱신:
   - [docs/PROGRESS.md](docs/PROGRESS.md) — 완료 / 진행 중 / 다음 할 일 / 기억할 사항
   - [docs/TODO.md](docs/TODO.md) — 끝난 항목 `[ ]` → `[x]` (기능은 **실기기에서 완료 기준을 확인한 것만**), 맨 위 진행 현황 숫자도. 체크박스는 **TODO.md에서만** 고친다
   - 그다음 `powershell -ExecutionPolicy Bypass -File scripts\sync-todo.ps1` → README 할 일 목록을 TODO.md와 **똑같이** 맞춘다 (대표 요청 2026-12-10: README = TODO 항상 같은 내용)
   - [README.md](README.md) — 마지막 갱신 날짜
   - 새 결정 → [docs/DECISIONS.md](docs/DECISIONS.md)
   - 화면이 바뀌면 → [docs/SCREENS.md](docs/SCREENS.md)의 그 화면, 공통 규칙이 바뀌면 [docs/UIUX.md](docs/UIUX.md) (**최종 상태만**, 변경 과정은 PROGRESS·DECISIONS에)
   - 새 용어가 생기면 → [docs/TERMS.md](docs/TERMS.md)
   - 구조가 바뀌면 → [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
   - 새 기능 → [docs/TEST_CHECKLIST.md](docs/TEST_CHECKLIST.md)에 대표 확인 항목 추가
5. `git push origin dev`
6. 무엇을 했는지 대표에게 쉬운 말로 요약한다.

대표가 **"문서화 해줘"**라고 하면 4번의 문서를 모두 함께 갱신한다.

---

## 6. 문서 목록

| 파일 | 내용 |
|---|---|
| [README.md](README.md) | 한눈에 보는 요약판: 결정 요약 + 진행 현황 |
| [docs/REQUIREMENTS.md](docs/REQUIREMENTS.md) | 요구사항 원문(대표 작성, 그대로 보존) + 정리 |
| [docs/DECISIONS.md](docs/DECISIONS.md) | 결정 사항과 이유(D-xxx), 미정 사항(U-xxx) |
| [docs/TODO.md](docs/TODO.md) | **할 일 목록** — 카테고리별 체크박스 (원본). README에 똑같이 복사됨 |
| [docs/FEATURES.md](docs/FEATURES.md) | **기능 정의서** — 기능별 설명 + 완료 기준 |
| [docs/UIUX.md](docs/UIUX.md) | 여러 화면 공통 UI/UX 규칙 (버튼·판·시간 표시·색 등)의 최종 결정 |
| [docs/SCREENS.md](docs/SCREENS.md) | 화면 설명 — 화면마다 배치·요소·누르면 되는 일·사용법 |
| [docs/TERMS.md](docs/TERMS.md) | 용어 정리 — 문서에서 쓰는 말과 뜻 |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | 앱 구조 (개발자 인수인계용) |
| [docs/PROGRESS.md](docs/PROGRESS.md) | 진행 상황 |
| [docs/TEST_CHECKLIST.md](docs/TEST_CHECKLIST.md) | 대표가 실기기에서 직접 확인하는 목록 |

---

## 7. 만들 때 꼭 지킬 것 (체크리스트)

| # | 확인할 것 |
|---|---|
| 1 | 되감기·앞으로는 **정확 탐색**만 쓴다. 키프레임 탐색(빠른 탐색)을 쓰는 코드를 넣지 않는다 (D-004) |
| 2 | 연속으로 누르면 **"현재 재생 위치"가 아니라 "마지막 목표 위치"**에서 더한다 — 이동 중에 또 눌러도 정확히 누적 (D-004) |
| 3 | 화면 두 번 톡톡(더블 탭)은 **버튼과 똑같은 정확 이동**으로만 (왼쪽 = 되감기, 오른쪽 = 앞으로, 같은 간격·목표 누적). 밀어서 이동·밝기·소리 같은 **다른 제스처는 넣지 않는다** (D-008) |
| 4 | 모든 시간 표시는 **0.1초 단위**까지 (예: `01:23:45.6`) — 1초 이동이 눈으로 확인돼야 한다 |
| 5 | 사람마다·영상마다 저장할 값(이동 간격, 속도, 자막 싱크, 구간, 마지막 위치)은 앱을 껐다 켜도 유지 |
| 6 | 한국 자막(SMI)은 **EUC-KR/CP949 글자 깨짐**을 반드시 시험한다 |
| 7 | 실기기(안드로이드 폰)에서 [docs/TEST_CHECKLIST.md](docs/TEST_CHECKLIST.md)의 해당 항목을 확인한 뒤에만 완료 |
