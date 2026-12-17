# 앱 구조 (개발자 인수인계용)

> 앱이 어떤 부품으로 이루어져 있는지 적습니다. 지금은 **계획**이고, 코드를 만들면 실제와 같게 고칩니다.
> 마지막 갱신: 2026-12-15 (열 수 없는 파일·재생 화면 마무리·같은 이름 자막 추가)

---

## 1. 전체 그림

```
[화면 (Flutter 위젯)]
   │  누름·표시
   ▼
[상태 관리]  — 지금 위치·목표 위치·속도·자막 싱크·A-B·간격
   │
   ▼
[PlayerService]  — media_kit Player를 감싸는 단 하나의 창구
   │                 (정확 이동·반복·속도·자막을 모두 여기서)
   ▼
[media_kit → mpv → FFmpeg]   영상·소리·자막 풀기
   
[저장소 (기기 안)]  — 최근 목록, 영상별 값, 앱 설정
```

- **화면은 media_kit을 직접 부르지 않는다.** 반드시 `PlayerService`를 거친다 — 정확 이동(D-004) 규칙을 한 곳에서 지키기 위해.

## 2. 폴더 계획

> 2026-12-15 현재 만들어진 것: `main.dart`, `features/home/home_screen.dart`(S1, 영상 열기·최근 목록), `services/file_service.dart`·`services/settings_store.dart`·`common/saved_settings.dart`·`common/recent_videos.dart`(파일 고르기·저장·최근 목록·이어 보기), `common/playback_speed.dart`(속도), `test/saved_settings_test.dart`·`test/recent_videos_test.dart`·`test/playback_speed_test.dart`, `features/player/player_screen.dart`, `features/player/seek/seek_target.dart`, `services/player_service.dart`, `common/time_format.dart`, `test/time_format_test.dart`, `test/seek_target_test.dart`, `features/settings/settings_screen.dart`(S3), `common/haptics.dart`, `features/player/subtitles/embedded_subtitle.dart`(영상 안 자막), `features/player/subtitles/`(문장 목록·SMI·SRT/VTT·ASS/SSA·SUB/TXT 읽기·인코딩 판별·화면 그리기·줄바꿈·자막 설정·자막 판·시험용 자막), `test/subtitles_test.dart`·`subtitle_formats_test.dart`·`subtitle_settings_test.dart`·`sample_subtitle_test.dart`·`line_break_test.dart` (F1 뼈대 + F4 정확 이동 + F5·F6 자막 대부분). 나머지는 계획.

```
lib/
  main.dart
  app/                 앱 시작, 화면 이동(라우팅), 테마
  features/
    home/              S1 최근 목록
    player/            S2 재생 화면, 아래 줄·위 줄 버튼
      seek/            F4 정확 이동 (목표 위치 누적)
      subtitles/       F5·F6 자막·싱크
      loop/            F7 구간 반복
      speed/           F8 속도
    settings/          S3 설정
  services/
    player_service.dart     media_kit 감싸기
    file_service.dart       파일 고르기 (안드로이드 기본 창)
    settings_store.dart     기기 안 저장
  common/              시간 표시(0.1초) 등 공통 부품
test/                  자동 시험 (시간 계산·누적 이동·A-B 검사)
docs/                  문서
```

## 3. 핵심 동작 설계

### 3-1. 정확 이동 (F4, D-004)
- 엔진 시작 시: `hr-seek=yes` (항상 정확 탐색).
- `PlayerService`가 `targetPosition`(목표 위치)을 들고 있는다.
  - 이동 버튼: `targetPosition = clamp(targetPosition ?? 현재위치, 0, 길이) ± 간격` → `seek(targetPosition)` (절대 위치 + exact).
  - 이동이 끝나 재생 위치가 목표에 닿으면 `targetPosition = null`.
- 이렇게 하면 빠르게 여러 번 눌러도 "아직 안 바뀐 현재 위치"에 더하는 실수가 없다.
- 구현 (2026-12-11): 계산은 `features/player/seek/seek_target.dart`의 `SeekTarget`(화면·엔진과 분리, 자동 시험 `test/seek_target_test.dart`), 호출은 `PlayerService.seekStep()` 한 곳 — 버튼과 두 번 톡톡이 모두 여기를 거친다.
  - **도착 판정**: 재생 위치가 `목표 ~ 목표+0.3초` 안에 들어오면 도착. 앞으로 이동 중의 옛 위치는 목표보다 앞, 되감기 중의 옛 위치는 목표보다 1초 이상 뒤라서 헷갈리지 않는다.
  - **목표 버림**: 3초 넘게 도착 소식이 없으면 목표를 버리고 현재 위치 기준으로 돌아간다 (이동 실패 대비).
  - **끝 제한**: 끝보다 뒤로 가면 `길이 − 0.1초`에서 멈춤 (정확히 끝으로 가면 재생이 끝나 버림).

### 3-2. 구간 반복 (F7)
- 규칙은 `features/player/loop/ab_loop.dart`의 `AbLoop` (화면·엔진과 분리, 값이 바뀌면 새 값을 돌려주는 방식, 자동 시험 `test/ab_loop_test.dart`). 판은 `loop/loop_panel.dart`.
  - `quickPress` = [A-B] 한 번 (A → B+반복 시작 → 해제), `withA`/`withB` = 판의 미세 조정·직접 입력. 잘못된 값이면 `LoopError`를 돌려준다 (B ≤ A, 0.3초보다 짧음, A 없이 B).
  - 값은 0.1초 단위로 자르고 영상 길이 안으로 맞춘다.
- **B 판정** (`onPosition(previous, current)`): 위치 알림이 올 때마다 직전 위치와 지금 위치를 넘겨 **`직전 < B ≤ 지금`이고 그 차이가 1초 미만**일 때만 A로. 1초 이상 뛴 건 재생이 아니라 [앞으로]·이동이므로 끌어오지 않는다 (D-011). 3배 속도에서도 알림 간격은 0.3초 안팎이라 1초 기준에 걸리지 않는다.
  - "B를 지나쳤는지"로 보므로 알림이 B를 조금 넘어서 와도 놓치지 않는다. 지나치는 양은 알림 간격만큼(1배 약 0.1초) — 미리 이동하는 보정은 아직 넣지 않았다. 실기기에서 거슬리면 그때 넣는다.
- A로 갈 때는 `PlayerService.jumpTo()` — 되감기·앞으로의 "마지막 목표 위치"를 버리고 정확 이동한다. 안 버리면 반복 직후 되감기가 반복 전 목표에서 계산된다.
- 횟수: `heard`(지금 몇 번째)를 B에 닿을 때마다 1 올리고, 정한 횟수에 닿으면 `LoopFinished` → 반복을 끄고 그대로 재생. `heard`는 저장하지 않는다 (다시 켜면 1번째부터).
- 저장: `VideoPrefs.loop` (영상마다, `aMs`·`bMs`·`enabled`·`count`). 읽을 때 망가진 값은 버린다 (B ≤ A면 B 없음·반복 끔).
- 시간 직접 입력 읽기는 `common/time_format.dart`의 `parsePlayTime()`.

### 3-3. 자막 (F5·F6)
- **앱이 자막을 직접 읽고 그린다 (D-012).** mpv의 자막 표시는 끈다 — 두 벌이 겹쳐 보이지 않게.
- **그리기** (`subtitles/subtitle_layer.dart`): 영상 칸 맨 아래 가운데, 흰 글자 + 검은 테두리(같은 글자를 선·채움 두 번), 크기 4단계(`SubtitleSize`). 손가락 입력을 받지 않아 두 번 톡톡이 그대로 된다. media_kit `Video`의 자체 자막 표시는 `SubtitleViewConfiguration(visible: false)`로 끈다.
- **줄바꿈** (`subtitles/line_break.dart`): Flutter는 한글 낱말 가운데서도 줄을 바꾸므로, 낱말 안 글자 사이에 보이지 않는 글자 U+2060(줄 바꾸지 말라는 표시)을 끼워 띄어쓰기에서만 넘긴다.
- **형식 고르기** (`subtitles/subtitle_loader.dart`): 확장자가 아니라 내용으로 — SMI(`<SYNC`) → ASS/SSA(`[Events]`·`Dialogue:`) → SRT/VTT(`-->`) → SUB/TXT(MicroDVD `{장면}{장면}`·SubViewer·TMPlayer). 분명한 표시가 있는 형식부터 봐서, ASS 글자 안에 `-->`가 있어도 ASS로 읽힌다. MicroDVD는 장면 번호라 초당 장면 수(fps)가 필요 — 파일에 적혀 있으면 그 값, 없으면 23.976 (TODO: 영상의 실제 값을 넘기기).
- **자막 설정** (`subtitles/subtitle_settings.dart`, 순수 Dart): 켜짐·언어·글자 크기·싱크를 한 묶음(불변 값)으로. 재생 화면이 이 값 하나만 갖고, [CC]·자막 판은 새 값을 만들어 넘긴다. 싱크는 늘 0.1초 단위·±10분 안.
- **자막 판** (`subtitles/subtitle_panel.dart`): S2-a. 판은 값을 갖지 않고 재생 화면의 값을 읽어 그린다. 판이 열린 동안 재생 화면은 자막을 영상 칸 맨 위로 옮긴다 (판에 가리지 않게).
- **시험용 자막** (`subtitles/sample_subtitle.dart`, 개발용): 직접 쓴 두 언어 SMI를 CP949 바이트로 바꿔 실제 읽기 길을 거친다. 개발용 시험 영상에만 붙는다.
- 흐름: 자막 파일 → **글자 인코딩 판별**(UTF-8 BOM → UTF-8 시도 → 실패 시 CP949/EUC-KR — `cp949_codec`, D-017) → **형식별 읽기**(SMI·SRT·VTT·ASS/SSA·SUB·TXT) → 자막 문장 목록 `[{시작, 끝, 글자, 언어}]` → 화면 위젯이 재생 위치에 맞는 문장을 그림.
- **싱크** = 문장을 찾을 때 `재생 위치 − 싱크 값`으로 찾는다 (mpv `sub-delay`는 안 씀). 문장 목록 자체는 고치지 않는다.
- **SMI 여러 언어**: 앱이 `<P Class=KRCC>`·`ENCC` 같은 클래스별로 나눠 언어 목록을 만든다.
- **영상 안에 든 자막(MKV 등)**: mpv가 그 트랙을 읽되 화면 표시는 끄고, 지금 문장 글자(`sub-text`)를 받아 앱이 그린다. 이 경우 문장 목록이 없어 문장 이동·목록은 안 될 수 있다 — 1단계에서 시험.
- **ASS/SSA 꾸밈**(색·위치·효과)은 글자만 가져오고 꾸밈은 단순화한다.
- 문장 목록이 있으므로 나중 후보 기능(두 언어 동시, 이전/다음 문장, 한 문장 반복, 문장 목록·단어장)을 이 구조 위에 얹을 수 있다.

### 3-4. 속도 (F8)
- `rate` 1.0/1.5/2.0/2.5/3.0. 음높이 보정(mpv `audio-pitch-correction`, 기본 켜짐) 확인.
- 구현 (2026-12-15): 순서·표시(`1.5배`)·저장 값 다듬기는 `common/playback_speed.dart`(순수 Dart, `test/playback_speed_test.dart`). 엔진은 `PlayerService.setRate()` → media_kit `setRate` → mpv `speed`. `audio-pitch-correction=yes`는 `hr-seek`와 같이 엔진 시작 때 직접 건다.
- media_kit의 `PlayerConfiguration(pitch: true)`는 켜지 않는다 — 켜면 `audio-pitch-correction`을 끄고 `scaletempo` 필터로 바꿔서, 목소리 높이 유지가 우리 손을 벗어난다.
- 속도는 앱 전체 값(`AppPrefs.speed`, 저장 칸 `app`). 재생 화면은 열 때 **속도를 먼저 걸고** 영상을 연다 (열자마자 1배로 잠깐 나오지 않게).

### 3-5. 저장 (F9, D-019)
- `services/settings_store.dart`: `shared_preferences`의 "미리 읽어 두기"(`SharedPreferencesWithCache`) 방식. `main()`에서 앱이 뜨기 전에 한 번 모두 읽고, 화면에 넘긴다 — 재생 화면이 처음값으로 깜빡이지 않게.
- 저장 칸: `app` = 앱 전체 값(이동 간격·자막 글자 크기·속도), `video:<영상 주소>` = 영상마다 값(자막 켜짐·언어 번호·싱크·자막 파일 주소/이름·구간 반복), `subtitleFolders` = 같은 이름 자막을 찾을 허락 폴더 주소 목록(3-7). 값은 JSON.
- 값 모양과 JSON 읽기·쓰기는 `common/saved_settings.dart`(순수 Dart, `test/saved_settings_test.dart`). 읽을 때 망가진 칸은 그 칸만 처음값으로.
- **같은 파일 알아보기 (D-022)**: 안드로이드 파일 창은 같은 파일에도 고른 곳에 따라 다른 주소(`media.documents/…video:N` / `externalstorage/…`)를 준다. 홈이 재생 화면을 열기 전에 `SettingsStore.markPicked(uri, name, size)` → `RecentVideos.picked`가 이름+크기가 같은 예전 줄을 새 주소로 합치고, `video:<예전 주소>` 저장값도 옮긴다. 저장값의 이름표는 여전히 주소다.
- 재생 화면은 값이 바뀔 때마다 바로 저장한다 (저장 버튼 없음, 앱이 갑자기 꺼져도 남게).
- 영상 구분 키 = 파일 고르기 창이 준 `content://` 주소. 파일을 옮기면 다른 영상으로 본다 (알아보기는 나중, D-015). 단, 가상 폰에서 같은 저장소 안 이름 바꾸기·폴더 옮기기(`mv`)는 안드로이드가 주소를 따라가 그대로 열렸다 (2026-12-15).
- **최근 목록·마지막 위치** (F2-3·F2-4·F9-1·F9-5): 저장 칸 `recent` = `[{주소, 이름, 본 시각, 위치ms, 길이ms}]`, 최근 것이 앞, 최대 50개. 규칙(맨 앞 올리기·지우기·이어 볼 위치·망가진 줄 빼기)은 `common/recent_videos.dart`(순수 Dart, `test/recent_videos_test.dart`).
  - 위치를 영상마다 자막 값(`video:`)이 아니라 목록에 둔 이유: 몇 초마다 바뀌고, 홈 카드가 위치·길이·날짜를 함께 보여 줘서.
  - 재생 화면이 저장하는 때: 5초마다, 일시정지할 때, 홈/다른 앱으로 나갈 때(앱 상태 변화), 화면을 닫을 때.
  - 이어 보기: 열 때 목록의 위치를 넘기고, `PlayerService.open(start:)`가 영상 길이가 알려지면 그 위치로 정확 탐색. media_kit `Media(start:)`는 가상 폰 `content://` 영상에서 듣지 않아 쓰지 않는다. 끝 5초 안까지 봤으면 처음부터.
  - 여는 동안 잠깐 나오는 0초가 저장 위치를 덮어쓰지 않도록, 이어 볼 위치에 도착하기(또는 사용자가 직접 이동하기) 전에는 위치를 저장하지 않는다.
  - 홈은 `SettingsStore.recentChanges`를 듣는다 — 뒤로 가기 때 홈이 먼저 보이고 마지막 저장은 그 뒤에 일어나기 때문.
  - 파일이 아직 열리는지: `FileService.canOpenAll` → `MainActivity`의 `canOpenAll`(실제로 열어 보고 닫음, 따로 일하는 줄). 홈이 뜰 때·재생에서 돌아올 때·다른 앱에서 돌아올 때 확인.

### 3-6. 파일 고르기 (F2-1·F5-3, D-018)
- 안드로이드: `MainActivity.kt`가 채널 `langstudytool/files`로 여섯 가지를 제공 — `pickVideo`(영상 형식만 보이게), `pickSubtitle`(모든 파일), `readBytes`(자막 내용 읽기, 20MB까지, 따로 일하는 줄에서), `canOpenAll`(최근 목록 카드마다 파일이 아직 열리는지), `pickFolder`·`listSubtitleFiles`(3-7).
- 고른 파일은 복사하지 않고 `content://` 주소를 돌려준다. media_kit이 이 주소를 직접 연다. 고를 때 "계속 읽기 권한"(`takePersistableUriPermission`)을 받아 앱을 껐다 켜도 저장해 둔 자막 파일을 다시 읽는다.
- 화면 쪽 창구: `services/file_service.dart` (`FileService`). 아이폰은 아직 없음 — 부르면 "안드로이드에서만" 오류.
- 홈(`features/home/home_screen.dart`, S1)은 [+ 영상 열기] + 최근 본 영상 카드(3-5). 디버그 빌드에는 개발용 인터넷 시험 영상 버튼이 있다 (가상 폰에 영상이 없어서).

### 3-7. 같은 이름 자막 자동 (F5-2, D-020)
- 왜 폴더 허락이 필요한가: 파일 고르기 창으로 고른 영상은 **그 파일 하나만** 읽을 권한이 있어 옆의 `영화.smi`를 볼 수 없다.
- `pickFolder(near)`: `ACTION_OPEN_DOCUMENT_TREE` + 계속 읽기 권한. `near`(영상 주소)가 `com.android.externalstorage.documents` 주소면 문서 id의 마지막 `/` 앞을 폴더로 보고 `EXTRA_INITIAL_URI`로 그 폴더에서 창을 연다. "동영상" 모아 보기(`media` 주소)로 고른 영상은 폴더를 알 수 없어 기본 위치에서 열림.
- `listSubtitleFiles(trees)`: 허락 폴더마다 `DocumentsContract` 자식 목록을 넓이 우선으로 하위 4단계까지 훑어 자막 확장자 파일의 (이름, 주소)를 모은다. 5000개를 보면 멈춤. 따로 일하는 줄. 권한이 풀린 폴더는 건너뜀.
- 어떤 파일을 고를지는 순수 Dart `features/player/subtitles/same_name_subtitle.dart`의 `bestSameNameSubtitle` (`test/same_name_subtitle_test.dart`): 확장자만 다른 이름 우선 → `이름.ko.srt` 같은 영문 2~5자 언어 표시. 같은 순위면 SMI → SRT → ASS → SSA → VTT → SUB → TXT. 셋째 순위로 `movieTitleKey`(제목+연도 또는 제목+S01E01)가 같은 자막 (D-022).
- 재생 화면: 영상이 열린 뒤 `_chooseSubtitleAfterOpen`(3-10의 순서)에서 저장된 자막이 없을 때 `_findSameNameSubtitle` → 그래도 없고 영상 안 자막도 없을 때, 허락 폴더가 하나도 없으면 앱이 켜져 있는 동안 한 번만 안내(스낵바) → [폴더 허락]이면 `_grantFolderAndFind`. 찾으면 영상마다 저장(3-5)하므로 다음부터는 폴더를 다시 훑지 않는다. 찾는 사이 사용자가 자막을 직접 고르면 덮어쓰지 않는다.

### 3-8. 영상 열기 결과 (F2-5)
- `PlayerService.open()`은 `OpenResult`(`opened`·`engineError`·`timedOut`)를 돌려준다. mpv는 열지 못해도 예외를 던지지 않고 기록(`player.stream.error`)만 남기므로, 영상 길이가 알려질 때까지 0.1초마다 보고 — 오류 기록 뒤 1.5초가 지나도 길이가 없으면 `engineError`, 15초면 `timedOut`.
- 실패하면 재생 화면이 `FileService.canOpenAll`로 파일이 아직 열리는지 다시 보고 `features/player/open_failure.dart`의 `OpenFailure.classify`로 안내를 고른다 (못 열면 "찾을 수 없음", 엔진 오류면 "형식", 아니면 "너무 오래"). 형식 오류만 최근 목록에서 뺀다 (`test/open_failure_test.dart`).

### 3-9. 재생 화면 버튼 보이기/숨기기·가로 화면 (F3)
- 규칙은 순수 Dart `features/player/controls_visibility.dart`(`ControlsVisibility`, `test/controls_visibility_test.dart`): 보이고 + 재생 중 + 붙잡은 것 없음 → 3초 뒤 숨김. `touched()`는 3초를 다시 셈, `hold()`/`release()`는 판 열기·진행 막대 끄기가 붙잡는 횟수.
  - **손가락 수를 세지 않는 이유**: 안드로이드의 "전체 화면 보기" 첫 안내 창처럼 시스템 창이 손 뗌 신호를 가져가면 수가 어긋나 영영 안 숨는다 (가상 폰에서 겪음).
- 판은 모두 `_withPanel`로 감싸 열려 있는 동안 붙잡는다. 진행 막대(`_ProgressBar`)는 끄는 동안 붙잡고, 놓으면 0.1초 단위로 자른 시각으로 `PlayerService.jumpTo`(정확 탐색). 놓은 뒤 1초는 동그라미를 목표 자리에 붙잡아 탐색 중 옛 위치로 튀어 보이지 않게.
- 가로/세로는 `MediaQuery` 방향으로 나눠 그린다(`_buildLandscape`·`_buildPortrait`). 가로에선 `SystemUiMode.immersiveSticky`(상태 표시줄 숨김), 세로·화면을 닫을 때는 `edgeToEdge`로 돌린다. 재생 상태는 화면이 아니라 `PlayerService`에 있어 돌려도 그대로.
- 화면 꺼짐 방지·나가면 일시정지·돌아와도 멈춤은 media_kit `Video`의 `wakelock`·`pauseUponEnteringBackgroundMode`·`resumeUponEnteringForegroundMode` (기본값과 같지만 공부 앱의 약속이라 코드에 명시).


### 3-10. 영상 안 자막 (D-021)
- D-012대로 앱이 그린다: mpv가 지금 보여 줄 글자(`sub-text`)를 media_kit `player.stream.subtitle`로 받아 `subtitles/subtitle_layer.dart`의 `EngineSubtitleLayer`가 파일 자막과 같은 모양으로 그린다. 엔진 자체 그리기는 꺼 둔다(media_kit의 `sub-visibility=no` + `Video`의 `SubtitleViewConfiguration(visible: false)`).
- 트랙 목록·고르기: `PlayerService.embeddedSubtitles`(`state.tracks.subtitle`에서 `auto`·`no`·외부 파일 트랙을 뺀 것), 열자마자는 목록이 늦게 와서 `embeddedSubtitlesSoon`(최대 1초 기다림). `selectEmbedded(id)`/`null`=끔. 이름·고르기 규칙은 순수 Dart `subtitles/embedded_subtitle.dart`(`label`, `pickEmbedded`: 저장한 id → "기본" 표시 → 첫 번째, `test/embedded_subtitle_test.dart`).
- 싱크: `setSubtitleDelay` → mpv `sub-delay`(초, + = 늦게). **멈춰 있으면 mpv가 글자를 다시 고르지 않아** 같은 자리로 정확 탐색해 새로 고친다.
- 재생 화면은 영상 안 자막도 `SubtitleSettings` 하나로 다룬다: 트랙마다 빈 문장 목록의 `SubtitleTrack`(이름만)을 만들어 언어 줄·싱크·켜짐을 그대로 쓰고, 바뀌면 `_applyEmbedded`가 엔진에 전한다. 영상마다 `VideoPrefs.embeddedTrackId`로 저장.
- 고르는 순서(`_chooseSubtitleAfterOpen`, 영상이 열린 뒤): 저장한 파일 → 저장한 트랙 → 같은 이름 파일(3-7) → 영상 안 기본 트랙 → 폴더 허락 안내. 파일 자막을 고르면 `_leaveEmbedded`로 엔진 트랙을 끈다.

### 3-11. ⋮ 메뉴 · 설정 화면 (S3)
- ⋮: `showModalBottomSheet`가 고른 일(`VoidCallback`)을 돌려주고, 판이 닫힌 **뒤에** 실행한다 — 판 위에서 파일 창·새 화면을 열면 버튼 숨김 붙잡기(3-9)가 꼬이므로.
- `features/settings/settings_screen.dart`(`SettingsScreen(store, fromPlayer)`): 값을 바꾸면 곧바로 `SettingsStore.saveApp`. 재생 화면은 돌아온 뒤 `store.app`을 다시 읽어 간격·크기·속도(`setRate`)를 맞추고, 인코딩이 바뀌었으면 지금 자막 파일을 다시 읽는다.
- `AppPrefs`에 `haptics`(처음 true)·`subtitleEncoding`(`SubtitleEncoding.auto/cp949/utf8`). 진동은 `common/haptics.dart`의 `Haptics.tap()` 한 곳으로 모아 `Haptics.enabled`로 끈다. 인코딩은 `SubtitleDecoder(encoding:)` — BOM이 있으면 늘 BOM이 먼저, 그다음 고정 인코딩, `auto`면 기존 판별.
- 폴더: `SettingsStore.removeSubtitleFolder` + `FileService.releaseFolder`(안드로이드 `releasePersistableUriPermission`). 이름 표시는 `folderLabel`(트리 주소 `/tree/` 뒤를 풀어 `Movies/study`, 다른 저장소는 `SD카드 · …`).
- 지우기: `clearAllVideoPrefs`(`video:` 키 모두), `clearRecent`. 재생 중에는 막는다 — 열린 영상이 닫힐 때 다시 저장하므로.
- 버전: `FileService.appVersion` → `MainActivity`의 `packageManager`(`versionName (versionCode)`). 라이선스: Flutter `showLicensePage` + `main.dart`의 `_addEngineLicenses`가 mpv·FFmpeg 안내를 `LicenseRegistry`에 더한다(패키지 목록에 자동으로 안 들어가서).
- 홈은 최근 목록 바뀜 알림을 **다음 장면에서** 반영한다(`addPostFrameCallback`) — 재생 화면의 `initState`/`dispose` 중에도 알림이 와서 바로 `setState`하면 오류.
## 4. 개발 환경

| 항목 | 내용 |
|---|---|
| PC | Windows 11 |
| 필요한 설치 | Flutter SDK, Android Studio(안드로이드 SDK), 안드로이드 폰(개발자 모드·USB 디버깅) |
| 아이폰 | Mac 또는 클라우드 빌드 (U-002) |
| Flutter | 3.50.2 stable (Dart 3.14.2), `C:\dev\flutter` |
| Android Studio | `C:\Program Files\Android\Android Studio` (winget 설치) |
| Android SDK | `C:\Android\Sdk` — 사용자 폴더(`C:\Users\Jaehyuk So`)에 띄어쓰기가 있어 NDK 빌드 오류를 피하려고 옮김. `flutter config --android-sdk`로 지정. 가상 폰(에뮬레이터) 포함 |
| JDK | Android Studio에 든 JDK 25 (`...\Android Studio\jbr`) — `flutter config --jdk-dir`로 지정 (대표 선택 2026-12-10) |
| 편집기 | VS Code + Flutter·Dart 확장 |
| 프로젝트 폴더 | `C:\dev\sosodori_LangStudyTool` (띄어쓰기 없는 경로 — 빌드 도구 오류 예방) |
| 참고 | `flutter doctor`의 Visual Studio 항목(윈도우 PC용 앱 빌드)은 이 앱에 필요 없어 무시한다 |
| 빌드에 필요한 SDK 부품 | Android SDK Platform 36, NDK 28.2.13676358 (Flutter 요구) — Android Studio SDK Manager로 설치 |
| 가상 폰 | `Medium_Phone_API_37.0`, 파일은 `D:\Android\avd\Medium_Phone.avd` (C 드라이브 공간 부족으로 옮김, 내부 저장 4GB) |
| 자동 시험 | `dart test` (개발용 도구 `test`, D-016). `flutter test`는 스마트 앱 컨트롤에 막혀 쓰지 않는다 |

### 4-1. 가상 폰에서 실행하기

```powershell
C:\Android\Sdk\emulator\emulator.exe -avd Medium_Phone_API_37.0 -gpu swiftshader_indirect
flutter run -d emulator-5554 --dart-define=LST_EMULATOR=true
```

- **`--dart-define=LST_EMULATOR=true`를 꼭 붙인다.** 가상 폰의 GPU 흉내는 mpv 기본 영상 출력(`vo=gpu`)과 맞지 않아 소리·시간은 흐르는데 화면만 까맣다. 이 옵션을 주면 `PlayerService`가 `vo=mediacodec_embed`(해독기가 화면에 바로 그림)로 바꾼다. **실제 폰 빌드에는 붙이지 않는다** (기본값이 더 검증됨).
- 빌드·실행은 대표의 PowerShell에서 한다 (터미널 패널도 됨). Claude 앱 안에서 돌리면 Gradle이 "loopback connection" 오류로 멈추고, 라이브러리 내려받기도 앱 전용 폴더에 들어가 대표 PowerShell에서 안 보인다 (그때는 `flutter pub get`을 다시).

### 4-2. 배포본(prod) 만들기 (D-025)

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build-release.ps1
```

- 결과: `build\release\LangStudyTool-<버전>.apk` — 앱 주소 `com.sosodori.langstudytool`, 이름 "LangStudyTool", 서명은 `<사용자 폴더>\keys`의 키.
- **Docker Desktop이 켜져 있어야 한다.** Windows의 `flutter build apk --release`는 스마트 앱 컨트롤이 배포본 도구(`gen_snapshot.exe`·`font-subset.exe`)를 막아 실패한다 → Docker 상자 `ghcr.io/cirruslabs/flutter:stable` 안 리눅스에서 만든다.
- 스크립트가 하는 일: 저장소를 읽기 전용으로 넣고 상자 안에 복사(Windows용 `build`·`.dart_tool`·`local.properties`와 안 섞이게) → 상자의 Flutter를 PC와 같은 판(`$flutterVersion`, 지금 3.50.2)으로 맞춤 → `flutter build apk --release` → APK를 `build\release`로. 상자 안 명령은 `scripts/build-release-inside.sh`(줄 끝 LF, `.gitattributes`).
- 내려받은 것은 Docker 볼륨 `lst-gradle`·`lst-pub`·`lst-flutter`·`lst-android`에 남는다 → 처음 약 25분, 다음부터 몇 분. Flutter 판을 올리면 `$flutterVersion`도 같이 고친다.
- 서명 확인: `apksigner verify --print-certs <apk>`의 SHA-256이 키 인증서와 같아야 한다 (첫 배포본 `0e5177…2719`).
- 폰에 깔 때: 같은 주소의 앱이 **다른 키로** 깔려 있으면 덮어쓰기가 안 된다 (지우고 깔아야 함 — 기록 사라짐). 같은 키 배포본끼리는 `adb install -r`로 기록을 지킨 채 업데이트된다.
