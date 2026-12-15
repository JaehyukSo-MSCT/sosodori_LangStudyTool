import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:flutter/services.dart';

import '../../common/haptics.dart';
import '../../common/playback_speed.dart';
import '../../common/recent_videos.dart';
import '../../common/saved_settings.dart';
import '../../common/time_format.dart';
import '../../services/file_service.dart';
import '../../services/player_service.dart';
import '../../services/settings_store.dart';
import 'controls_visibility.dart';
import 'loop/ab_loop.dart';
import 'loop/loop_panel.dart';
import 'open_failure.dart';
import 'subtitles/sample_subtitle.dart';
import '../settings/settings_screen.dart';
import 'subtitles/embedded_subtitle.dart';
import 'subtitles/same_name_subtitle.dart';
import 'subtitles/subtitle_decoder.dart';
import 'subtitles/subtitle_layer.dart';
import 'subtitles/subtitle_loader.dart';
import 'subtitles/subtitle_panel.dart';
import 'subtitles/subtitle_settings.dart';
import 'subtitles/subtitle_track.dart';

/// 개발용 시험 영상 (홈의 "개발용: 시험 영상" 버튼, 디버그 빌드에서만 보임).
///
/// 가상 폰에는 영상 파일이 없어서 둔다. 저작권 문제가 없는
/// 공개 영상(Sintel 예고편 52초, Blender Foundation, CC BY 3.0)을 인터넷에서 바로 재생한다.
/// 영상 파일을 저장소에 넣지 않기 위해 주소로 연다 (CLAUDE.md 4장).
/// 처음 쓴 구글 예제 주소는 2026-12 기준 403(접근 거부)이라 Blender 공식 주소로 바꿨다.
const String kSampleVideoUrl =
    'https://download.blender.org/durian/trailer/sintel_trailer-480p.mp4';

/// S2 재생 화면 (F1 뼈대 + F2 영상 열기 + F4 정확 이동 + F5·F6 자막 + F9 값 저장·이어 보기).
/// 영상 + 재생/일시정지 + 0.1초 시간 표시 + 되감기·앞으로 + 이동 간격 고르기 + 두 번 톡톡
/// + 자막 표시·[CC] 켜기/끄기·자막 판(파일·언어·글자 크기·싱크).
/// + 속도(F8). 나머지 버튼(←·⋮·A-B)과 버튼 숨기기는 F3·F7에서 SCREENS.md S2대로 채운다.
class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.uri,
    required this.title,
    required this.store,
    this.useSampleSubtitle = false,
  });

  /// 영상 주소. 파일 고르기 창이 준 `content://…` (또는 개발용 인터넷 주소).
  /// 영상마다 저장하는 값의 이름표로도 쓴다.
  final String uri;

  /// 위 줄에 보일 파일 이름.
  final String title;

  final SettingsStore store;

  /// 개발용 시험 영상일 때만 true — 시험용 자막(sample.smi)을 붙인다.
  final bool useSampleSubtitle;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with WidgetsBindingObserver {
  final PlayerService _service = PlayerService();

  static const FileService _files = FileService();

  /// 이동 간격(초). 되감기·앞으로가 같은 값을 쓴다 (D-011). 앱 전체 값으로 저장 (F9-3).
  late int _stepSeconds;

  /// 재생 속도 1·1.5·2·2.5·3배 (F8). 앱 전체 값으로 저장 (F8-4·F9-3, D-013).
  late double _speed;

  /// 자막 설정: 켜짐·언어·글자 크기·싱크 (F5·F6). 값은 여기 한 곳에만 있다.
  /// 글자 크기는 앱 전체, 나머지는 영상마다 저장한다 (F9-2·F9-3, D-019).
  late SubtitleSettings _subtitles;

  /// 지금 자막 파일의 이름·주소. 자막이 없으면 null.
  /// 영상 안 자막을 쓰는 중이면 이름은 [_kEmbeddedName], 주소는 null.
  String? _subtitleName;
  String? _subtitleUri;

  /// 영상 안 자막(MKV 등) 트랙들 — 영상이 열린 뒤에 알게 된다 (D-005·D-012).
  List<EmbeddedSubtitle> _embedded = const [];

  /// 영상 안 자막을 쓰는 중인지. 이때 `_subtitles.tracks`는 트랙 이름만 든 빈 문장 목록이다 —
  /// 자막 판의 언어 고르기·켜짐·싱크를 파일 자막과 똑같이 쓰려고. 글자는 엔진에서 받는다.
  bool _usingEmbedded = false;

  static const String _kEmbeddedName = '영상 안 자막';

  /// 화면을 열 때 읽은 영상마다 값 — 영상이 열린 뒤 자막을 정할 때 쓴다.
  late VideoPrefs _startPrefs;

  /// 자막 파일을 읽을 때 쓰는 글자 인코딩 (설정 화면 S3). 설정에서 바꾸고 돌아오면 다시 읽는다.
  late SubtitleEncoding _encoding;

  /// 화면 가운데 잠깐 표시 (UIUX 4장, 0.6초). 예: `자막 꺼짐`, `자막 +1.2초`.
  String? _flash;
  Timer? _flashTimer;

  @override
  void initState() {
    super.initState();
    // 저장된 값으로 시작한다. 처음 여는 영상이면 영상마다 값은 처음값 (D-019).
    final AppPrefs app = widget.store.app;
    final VideoPrefs video = widget.store.video(widget.uri);
    _stepSeconds = app.stepSeconds;
    _speed = app.speed;
    _loop = video.loop;
    _subtitles = SubtitleSettings(
      enabled: video.subtitlesEnabled,
      size: app.subtitleSize,
    ).withOffset(video.offset);
    if (widget.useSampleSubtitle) {
      _subtitleName = kSampleSubtitleName;
      _subtitles = _subtitles
          .withTracks(loadSampleSubtitles())
          .withTrackIndex(video.trackIndex);
    } else if (video.subtitleUri != null) {
      _restoreSubtitle(video);
    }
    // 자막 파일이 없으면 영상이 열린 뒤 _chooseSubtitleAfterOpen이 정한다:
    // 영상 안 자막(저장해 둔 것) → 같은 이름 자막 파일(F5-2) → 영상 안 자막 → [폴더 허락] 권하기.
    // 영상 안 자막은 영상을 열어야 알 수 있어서 여기서는 못 정한다.
    _startPrefs = video;
    _encoding = app.subtitleEncoding;
    // 이어 보기 (F9-1): 전에 본 영상이면 마지막 위치부터. 다 봤으면 처음부터.
    final Duration resumeFrom =
        RecentVideos.find(widget.store.recent, widget.uri)?.resumePosition ??
        Duration.zero;
    _resumeFrom = resumeFrom > Duration.zero ? resumeFrom : null;
    widget.store.markOpened(widget.uri, widget.title);
    // 속도를 먼저 걸고 연다 — 열자마자 잠깐 1배로 나오지 않게 (F8-4 마지막 속도 기억).
    _service.setRate(_speed).whenComplete(() => _openVideo(resumeFrom));
    _playingSub = _service.playingStream.listen((playing) {
      if (!playing) _savePosition(); // 일시정지하면 바로 저장
      _controls.setPlaying(playing); // 재생 중이면 3초 뒤 버튼 숨김, 멈추면 보임 (F3-6)
    });
    // 재생 중에는 몇 초마다 저장 — 앱이 갑자기 꺼져도 위치가 거의 남는다 (F9-5).
    _positionTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _savePosition(),
    );
    // 구간 반복 (F7): 위치가 들어올 때마다 "B를 지나갔는지" 본다.
    _loopSub = _service.positionStream.listen(_onPositionForLoop);
    WidgetsBinding.instance.addObserver(this);
  }

  /// 못 열었을 때의 이유 (F2-5). null이면 정상 (또는 아직 여는 중).
  OpenFailure? _failure;

  Future<void> _openVideo(Duration start) async {
    final OpenResult result = await _service.open(widget.uri, start: start);
    if (!mounted) return;
    if (result == OpenResult.opened) {
      _chooseSubtitleAfterOpen();
      return;
    }
    // 파일을 아직 읽을 수 있는지 한 번 더 본다 — 이유를 나누려고 (open_failure.dart).
    bool readable = true;
    try {
      readable = (await _files.canOpenAll([widget.uri])).first;
    } on Object {
      readable = true; // 확인조차 못 하면 형식 문제로 본다
    }
    if (!mounted) return;
    final OpenFailure failure = OpenFailure.classify(
      engineError: result == OpenResult.engineError,
      readable: readable,
    );
    if (failure.removeFromRecent) widget.store.removeRecent(widget.uri);
    setState(() => _failure = failure);
  }

  /// 구간 반복 A·B·켜짐·횟수 (F7). 영상마다 저장 (F7-10).
  late AbLoop _loop;
  StreamSubscription<Duration>? _loopSub;
  Duration _lastPosition = Duration.zero;

  void _onPositionForLoop(Duration current) {
    final Duration previous = _lastPosition;
    _lastPosition = current;
    final LoopStep step = _loop.onPosition(
      previous: previous,
      current: current,
    );
    switch (step) {
      case LoopNothing():
        return;
      case LoopJumpToA(:final AbLoop loop):
        // A로 돌아갈 때는 아무것도 띄우지 않는다 — 듣기를 방해하지 않게 (UIUX 4장).
        _lastPosition = loop.a!;
        _service.jumpTo(loop.a!);
        setState(() => _loop = loop);
      case LoopFinished(:final AbLoop loop):
        // 정한 횟수를 다 들음 → 반복을 끄고 그대로 이어서 재생 (D-014).
        setState(() => _loop = loop);
        _saveVideoPrefs();
    }
  }

  /// 구간 값이 바뀔 때 — [A-B] 버튼과 구간 반복 판이 모두 여기로 온다.
  /// 반복이 새로 켜지면 A로 가서 첫 번째 듣기를 시작한다 (F7-2).
  void _setLoop(AbLoop next) {
    final bool startNow = next.enabled && !_loop.enabled;
    setState(() => _loop = next);
    if (startNow) {
      _lastPosition = next.a!;
      // 반복을 켜는 건 "이 구간을 듣겠다"는 뜻 — 멈춰 있거나 영상 끝에서 섰어도 재생한다.
      _service.jumpTo(next.a!).whenComplete(_service.play);
    }
    _saveVideoPrefs();
  }

  /// [A-B] 한 번 = A → B(바로 반복) → 해제 (D-013).
  void _quickLoop() {
    Haptics.tap();
    final Duration position = _service.position;
    final Duration total = _service.duration;
    final Object result = _loop.quickPress(position, duration: total);
    if (result is LoopError) {
      _showFlash(result.message);
      return;
    }
    final AbLoop next = result as AbLoop;
    switch (_loop.nextQuickAction) {
      case QuickAction.setA:
        _showFlash('A ${formatPlayTime(next.a!, total: total)}');
      case QuickAction.setB:
        _showFlash('B ${formatPlayTime(next.b!, total: total)}');
      case QuickAction.clear:
        _showFlash('구간 해제');
    }
    _setLoop(next);
  }

  /// [A-B] 길게 누르기 = S2-b 구간 반복 판.
  Future<void> _openLoopPanel() async {
    await _withPanel(
      () => showLoopPanel(
        context: context,
        loop: () => _loop,
        position: () => _service.position,
        duration: () => _service.duration,
        onChanged: _setLoop,
      ),
    );
  }

  /// [A-B] 버튼 글자: 지금 상태와 다음에 누르면 할 일이 보이게.
  String get _loopLabel {
    if (_loop.enabled) {
      final int? times = _loop.count.times;
      return times == null ? '반복 중' : '반복 ${_loop.heard}/$times';
    }
    switch (_loop.nextQuickAction) {
      case QuickAction.setA:
        return 'A-B';
      case QuickAction.setB:
        return 'B 지정';
      case QuickAction.clear:
        return 'A-B 꺼짐';
    }
  }

  /// 이어 볼 위치. 영상이 그 위치에 도착하기 전에는 위치를 저장하지 않는다 —
  /// 여는 동안 잠깐 나오는 0초가 저장된 위치를 덮어쓰면 이어 보기가 사라지기 때문.
  /// 도착했거나 사용자가 직접 움직이면 null.
  Duration? _resumeFrom;

  StreamSubscription<bool>? _playingSub;
  Timer? _positionTimer;

  /// 마지막 위치 저장 (F9-1·F9-5).
  void _savePosition() {
    final Duration position = _service.position;
    final Duration duration = _service.duration;
    if (duration <= Duration.zero) return; // 아직 영상을 다 열지 못함
    final Duration? resumeFrom = _resumeFrom;
    if (resumeFrom != null) {
      if (position < resumeFrom - const Duration(seconds: 2)) return;
      _resumeFrom = null;
    }
    widget.store.savePosition(widget.uri, position, duration);
  }

  /// 홈 버튼·다른 앱으로 나갈 때도 저장 — 그 뒤 폰이 앱을 정리해 버려도 위치가 남게.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _savePosition();
  }

  /// 전에 이 영상에 골라 둔 자막 파일을 다시 읽는다 (F9-2).
  /// 파일이 지워졌거나 옮겨졌으면 자막 없이 재생하고 알려 준다.
  Future<void> _restoreSubtitle(VideoPrefs video) async {
    final List<SubtitleTrack>? tracks = await _readSubtitle(
      video.subtitleUri!,
      video.subtitleName,
    );
    if (!mounted) return;
    if (tracks == null) {
      _tell('저장해 둔 자막 파일(${video.subtitleName ?? ''})을 열 수 없습니다');
      return;
    }
    setState(() {
      _subtitleUri = video.subtitleUri;
      _subtitleName = video.subtitleName;
      _subtitles = _subtitles
          .withTracks(tracks)
          .withTrackIndex(video.trackIndex);
    });
  }

  /// 자막 파일을 읽어 문장 목록으로. 못 읽거나 문장이 하나도 없으면 null.
  Future<List<SubtitleTrack>?> _readSubtitle(String uri, String? name) async {
    try {
      final Uint8List bytes = await _files.readBytes(uri);
      final List<SubtitleTrack> tracks = SubtitleLoader(
        decoder: SubtitleDecoder(encoding: _encoding),
      ).load(bytes, fileName: name ?? '');
      return tracks.isEmpty ? null : tracks;
    } on Exception {
      return null;
    }
  }

  /// 영상이 열린 뒤 자막 정하기. 순서 (D-005 "SMI 우선" → 파일 자막이 영상 안 자막보다 먼저):
  /// 1. 저장해 둔 자막 파일이 있으면 그것 (initState에서 이미 읽는 중) — 엔진 자막은 끈다.
  /// 2. 저장해 둔 영상 안 자막이 있으면 그 트랙.
  /// 3. 허락 폴더에서 같은 이름 자막 파일 (F5-2, D-020). 찾으면 영상마다 저장되어 다음부터는 1번.
  /// 4. 영상 안 자막이 있으면 영상이 "기본"으로 정한 트랙 (없으면 첫 번째).
  /// 5. 아무것도 없고 허락 폴더도 없으면, 앱이 켜져 있는 동안 한 번만 [폴더 허락]을 권한다.
  Future<void> _chooseSubtitleAfterOpen() async {
    if (widget.useSampleSubtitle) return;
    _embedded = await _service.embeddedSubtitlesSoon();
    if (!mounted) return;
    setState(() {}); // ⋮ 메뉴에 "영상 안 자막"이 생긴다
    if (_startPrefs.subtitleUri != null) {
      await _service.selectEmbedded(null);
      return;
    }
    final String? savedId = _startPrefs.embeddedTrackId;
    if (savedId != null && _embedded.any((t) => t.id == savedId)) {
      _useEmbedded(pickEmbedded(_embedded, savedId: savedId)!, restore: true);
      return;
    }
    final List<String> folders = widget.store.subtitleFolders;
    if (folders.isNotEmpty &&
        await _findSameNameSubtitle(folders, quiet: true)) {
      return;
    }
    if (!mounted || _subtitleUri != null || _usingEmbedded) return;
    if (_embedded.isNotEmpty) {
      final int i = pickEmbedded(_embedded)!;
      _useEmbedded(i, restore: false);
      _tell('영상 안 자막을 켰습니다: ${_embedded[i].label(i)}');
      return;
    }
    if (folders.isEmpty && !_offeredFolder) {
      _offeredFolder = true;
      _offerFolder();
    }
  }

  /// 영상 안 자막 [index]번 트랙으로 바꾼다 (⋮ 메뉴·자동).
  /// [restore]면 저장해 둔 켜짐·싱크를 그대로 두고, 아니면 자막을 켠다 (보려고 고른 것이라서).
  void _useEmbedded(int index, {required bool restore}) {
    setState(() {
      _usingEmbedded = true;
      _subtitleUri = null;
      _subtitleName = _kEmbeddedName;
      SubtitleSettings next = _subtitles
          .withTracks([
            for (int i = 0; i < _embedded.length; i++)
              SubtitleTrack(label: _embedded[i].label(i), cues: const []),
          ])
          .withTrackIndex(index);
      if (!restore) next = next.withEnabled(true);
      _subtitles = next;
    });
    _applyEmbedded();
    _saveVideoPrefs();
  }

  /// 엔진에 지금 영상 안 자막 트랙과 싱크를 건다.
  void _applyEmbedded() {
    if (!_usingEmbedded || _embedded.isEmpty) return;
    final int i = _subtitles.trackIndex.clamp(0, _embedded.length - 1);
    _service.selectEmbedded(_embedded[i].id);
    _service.setSubtitleDelay(_subtitles.offset);
  }

  /// 자막 파일로 바꿀 때 — 엔진의 영상 안 자막을 끈다 (해독할 필요가 없으니).
  void _leaveEmbedded() {
    if (!_usingEmbedded) return;
    _usingEmbedded = false;
    _service.selectEmbedded(null);
  }

  /// 앱이 켜져 있는 동안 [폴더 허락] 권하기를 했는지 — 영상마다 묻지 않게.
  static bool _offeredFolder = false;

  void _offerFolder() {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('영상 폴더를 한 번 허락하면 같은 이름 자막이 저절로 붙습니다'),
          duration: const Duration(seconds: 6),
          action: SnackBarAction(
            label: '폴더 허락',
            onPressed: _grantFolderAndFind,
          ),
        ),
      );
  }

  /// [폴더 허락]: 폴더 고르기 창 → 허락 저장 → 같은 이름 자막 찾기.
  Future<void> _grantFolderAndFind() async {
    final PickedFile? folder;
    try {
      folder = await _files.pickFolder(near: widget.uri);
    } on PlatformException catch (e) {
      _tell(e.message ?? '폴더 고르기 창을 열 수 없습니다');
      return;
    } on UnsupportedError catch (e) {
      _tell('${e.message}');
      return;
    }
    if (folder == null) return; // 그냥 닫음
    await widget.store.addSubtitleFolder(folder.uri);
    await _findSameNameSubtitle(widget.store.subtitleFolders, quiet: false);
  }

  /// 허락 폴더들에서 같은 이름 자막을 찾아 붙인다. 붙였으면 true.
  /// [quiet]면 못 찾아도 말하지 않는다 (영상을 열 때마다 "없습니다"가 뜨면 성가시니까).
  Future<bool> _findSameNameSubtitle(
    List<String> folders, {
    required bool quiet,
  }) async {
    final List<PickedFile> files;
    try {
      files = await _files.listSubtitleFiles(folders);
    } on Object {
      return false;
    }
    if (!mounted || _subtitleUri != null) return false; // 그사이 직접 골랐으면 그대로
    final int? best = bestSameNameSubtitle(widget.title, [
      for (final PickedFile f in files) f.name,
    ]);
    if (best == null) {
      if (!quiet) _tell('이 폴더에 같은 이름 자막이 없습니다 (${widget.title})');
      return false;
    }
    final PickedFile found = files[best];
    final List<SubtitleTrack>? tracks = await _readSubtitle(
      found.uri,
      found.name,
    );
    if (!mounted || _subtitleUri != null) return false;
    if (tracks == null) {
      if (!quiet) _tell('자막으로 읽을 수 없는 파일입니다 (${found.name})');
      return false;
    }
    _leaveEmbedded();
    setState(() {
      _subtitleUri = found.uri;
      _subtitleName = found.name;
      _subtitles = _subtitles.withTracks(tracks).withEnabled(true);
    });
    _saveVideoPrefs();
    _tell('같은 이름 자막을 불러왔습니다: ${found.name}');
    return true;
  }

  /// ⋮ 메뉴 (SCREENS S2 위 줄): [자막 파일 고르기] · 영상 안 자막 트랙들 · [설정].
  /// 판(아래에서 올라옴)으로 연다 — 영상을 가리지 않는다 (UIUX 원칙 4).
  /// 고른 일은 판이 닫힌 **뒤에** 한다 — 파일 고르기 창·설정 화면이 판 위에 겹치지 않게.
  Future<void> _openMenu() async {
    final int? currentEmbedded = _usingEmbedded ? _subtitles.trackIndex : null;
    final VoidCallback? action = await _withPanel(
      () => showModalBottomSheet<VoidCallback>(
        context: context,
        backgroundColor: const Color(0xFF202020),
        barrierColor: Colors.black26,
        builder: (context) => _MenuSheet(
          embeddedLabels: [
            for (int i = 0; i < _embedded.length; i++) _embedded[i].label(i),
          ],
          currentEmbedded: currentEmbedded,
          onPickFile: _pickSubtitleFile,
          onEmbedded: (i) {
            _useEmbedded(i, restore: false);
            _showFlash('영상 안 자막: ${_embedded[i].label(i)}');
          },
          onSettings: _openSettings,
        ),
      ),
    );
    action?.call();
  }

  /// 설정 화면 (S3). 돌아오면 바뀐 앱 전체 값을 다시 읽어 바로 쓴다.
  Future<void> _openSettings() async {
    await _withPanel(
      () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SettingsScreen(store: widget.store, fromPlayer: true),
        ),
      ),
    );
    if (!mounted) return;
    final AppPrefs app = widget.store.app;
    setState(() {
      _stepSeconds = app.stepSeconds;
      _subtitles = _subtitles.withSize(app.subtitleSize);
    });
    if (app.speed != _speed) {
      setState(() => _speed = app.speed);
      _service.setRate(app.speed);
    }
    // 인코딩을 바꿨으면 지금 자막 파일을 새 인코딩으로 다시 읽는다 — 깨진 글자를 고치려고 바꾼 것이라서.
    if (app.subtitleEncoding != _encoding) {
      _encoding = app.subtitleEncoding;
      final String? uri = _subtitleUri;
      if (uri != null) {
        final List<SubtitleTrack>? tracks = await _readSubtitle(
          uri,
          _subtitleName,
        );
        if (!mounted || tracks == null || _subtitleUri != uri) return;
        setState(() {
          _subtitles = _subtitles
              .withTracks(tracks)
              .withTrackIndex(_subtitles.trackIndex);
        });
        _tell('자막을 ${app.subtitleEncoding.label}(으)로 다시 읽었습니다');
      }
    }
  }

  /// 자막 판 [고르기]/[바꾸기] (F5-3).
  Future<void> _pickSubtitleFile() async {
    final PickedFile? picked;
    try {
      picked = await _files.pickSubtitle();
    } on PlatformException catch (e) {
      _tell(e.message ?? '파일 고르기 창을 열 수 없습니다');
      return;
    } on UnsupportedError catch (e) {
      _tell('${e.message}');
      return;
    }
    if (picked == null) return; // 그냥 닫음
    final List<SubtitleTrack>? tracks = await _readSubtitle(
      picked.uri,
      picked.name,
    );
    if (!mounted) return;
    if (tracks == null) {
      _tell('자막으로 읽을 수 없는 파일입니다 (${picked.name})');
      return;
    }
    _leaveEmbedded();
    setState(() {
      _subtitleUri = picked!.uri;
      _subtitleName = picked.name;
      // 새 파일은 첫 번째 언어부터. 자막이 꺼져 있었으면 켠다 — 보려고 고른 것이라서.
      _subtitles = _subtitles.withTracks(tracks).withEnabled(true);
    });
    _saveVideoPrefs();
  }

  void _tell(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// 영상마다 값 저장 (F9-2). 값이 바뀔 때마다 바로 저장해서, 앱이 갑자기 꺼져도 남는다.
  void _saveVideoPrefs() {
    // 개발용 시험 영상은 시험용 자막이 늘 붙으므로 자막 파일 주소는 남기지 않는다.
    widget.store.saveVideo(
      widget.uri,
      VideoPrefs(
        subtitlesEnabled: _subtitles.enabled,
        trackIndex: _subtitles.trackIndex,
        offset: _subtitles.offset,
        subtitleUri: _subtitleUri,
        subtitleName: _subtitleUri == null ? null : _subtitleName,
        embeddedTrackId: _usingEmbedded && _embedded.isNotEmpty
            ? _embedded[_subtitles.trackIndex.clamp(0, _embedded.length - 1)].id
            : null,
        loop: _loop,
      ),
    );
  }

  /// 앱 전체 값 저장 (F9-3).
  void _saveAppPrefs() {
    widget.store.saveApp(
      // 진동·인코딩처럼 이 화면이 바꾸지 않는 값은 저장된 그대로 둔다.
      widget.store.app.copyWith(
        stepSeconds: _stepSeconds,
        subtitleSize: _subtitles.size,
        speed: _speed,
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _savePosition(); // 홈으로 돌아갈 때 — 엔진을 닫기 전에 위치를 읽어 둔다
    _positionTimer?.cancel();
    _playingSub?.cancel();
    _loopSub?.cancel();
    _flashTimer?.cancel();
    _controls.dispose();
    // 가로에서 숨긴 상태 표시줄을 홈 화면에서는 다시 보이게.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _service.dispose();
    super.dispose();
  }

  /// 되감기·앞으로 — 버튼과 두 번 톡톡이 모두 여기로 온다 (D-008: 둘은 똑같이 동작).
  void _seekStep({required bool forward}) {
    // 누름 반응: 아주 짧은 진동 — 화면을 안 봐도 눌렸는지 알게 (UIUX 2장, D-013).
    // 설정(S3)에서 끌 수 있다 — Haptics가 확인한다.
    Haptics.tap();
    _resumeFrom = null; // 사용자가 직접 움직였으면 그 위치를 저장해도 된다
    _service.seekStep(
      step: Duration(seconds: _stepSeconds),
      forward: forward,
    );
  }

  void _showFlash(String text) {
    _flashTimer?.cancel();
    setState(() => _flash = text);
    _flashTimer = Timer(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _flash = null);
    });
  }

  /// 자막 값이 바뀔 때 — [CC] 버튼과 자막 판이 모두 여기로 온다.
  /// 켜짐/꺼짐·싱크가 바뀌면 화면 가운데에 잠깐 알려 준다 (UIUX 4장).
  void _setSubtitles(SubtitleSettings next) {
    final SubtitleSettings before = _subtitles;
    setState(() => _subtitles = next);
    if (next.enabled != before.enabled) {
      _showFlash(next.enabled ? '자막 켜짐' : '자막 꺼짐');
    } else if (next.offset != before.offset) {
      _showFlash('자막 ${formatSubtitleOffset(next.offset)}');
    }
    if (next.size != before.size) _saveAppPrefs();
    if (_usingEmbedded &&
        (next.trackIndex != before.trackIndex ||
            next.offset != before.offset)) {
      _applyEmbedded(); // 영상 안 자막은 언어·싱크를 엔진에 건다
    }
    _saveVideoPrefs();
  }

  /// [CC] 한 번 = 자막 켜기/끄기 바로 (판 안 열림, F5-1).
  void _toggleSubtitles() {
    Haptics.tap();
    _setSubtitles(_subtitles.toggled());
  }

  /// 자막 판이 열려 있는지 — 열린 동안 자막을 위로 옮긴다.
  bool _subtitlePanelOpen = false;

  Future<void> _openSubtitlePanel() async {
    setState(() => _subtitlePanelOpen = true);
    await _withPanel(
      () => showSubtitlePanel(
        context: context,
        settings: () => _subtitles,
        onChanged: _setSubtitles,
        fileName: () => _subtitleName,
        onPickFile: _pickSubtitleFile,
        onFindInFolder: _grantFolderAndFind,
      ),
    );
    if (mounted) setState(() => _subtitlePanelOpen = false);
  }

  /// 속도 바꾸기 — [속도] 한 번 누르기(다음 속도)와 길게 눌러 고르기가 모두 여기로 온다.
  /// 화면 가운데 `1.5배`를 잠깐 보여 준다 (UIUX 4장).
  void _setSpeed(double next) {
    setState(() => _speed = next);
    _showFlash(formatSpeed(next));
    _service.setRate(next);
    _saveAppPrefs();
  }

  /// [속도] 한 번 = 다음 속도, 3배 다음은 1배 (F8-1, D-013).
  void _cycleSpeed() {
    Haptics.tap();
    _setSpeed(nextSpeed(_speed));
  }

  /// [속도] 길게 누르기 = S2-d 속도 고르기.
  Future<void> _pickSpeed() async {
    final double? picked = await _withPanel(
      () => showModalBottomSheet<double>(
        context: context,
        backgroundColor: const Color(0xFF202020),
        builder: (context) => _SpeedPicker(current: _speed),
      ),
    );
    if (picked != null && picked != _speed) _setSpeed(picked);
  }

  Future<void> _pickStep() async {
    final int? picked = await _withPanel(
      () => showModalBottomSheet<int>(
        context: context,
        backgroundColor: const Color(0xFF202020),
        builder: (context) => _StepPicker(current: _stepSeconds),
      ),
    );
    if (picked != null) {
      setState(() => _stepSeconds = picked);
      _saveAppPrefs();
    }
  }

  /// 조작 버튼 보이기/숨기기 (F3-6).
  late final ControlsVisibility _controls = ControlsVisibility(
    onChanged: () {
      if (mounted) setState(() {});
    },
  );

  /// 판을 여는 동안은 버튼을 숨기지 않는다 (UIUX 5장).
  Future<T> _withPanel<T>(Future<T> Function() open) async {
    _controls.hold();
    try {
      return await open();
    } finally {
      _controls.release();
    }
  }

  /// 진행 막대를 끌어 놓은 곳으로 **정확 이동** (F3-2). 0.1초 단위로 맞춘 그 시각으로 간다 —
  /// 끄는 동안 보여 준 숫자와 도착한 위치가 같게.
  void _seekToPosition(Duration target) {
    Haptics.tap();
    _resumeFrom = null;
    final Duration total = _service.duration;
    // 끝까지 끌면 끝 0.1초 전에서 멈춘다 — 정확히 끝으로 가면 재생이 끝나 버린다 (F4-6과 같음).
    Duration t = target;
    final Duration last = total - const Duration(milliseconds: 100);
    if (t > last) t = last;
    if (t < Duration.zero) t = Duration.zero;
    t = Duration(milliseconds: t.inMilliseconds - t.inMilliseconds % 100);
    _lastPosition = t; // 구간 반복: 이동이지 재생으로 B를 지난 게 아니다
    _service.jumpTo(t);
  }

  /// 가로면 상태 표시줄·아래 버튼 줄을 숨겨 영상을 화면 가득 (UIUX 7장).
  bool? _wasLandscape;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    if (landscape != _wasLandscape) {
      _wasLandscape = landscape;
      SystemChrome.setEnabledSystemUIMode(
        landscape ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    return Scaffold(
      // 재생 화면 바탕은 검정 (UIUX 8장).
      backgroundColor: Colors.black,
      body: Listener(
        // 화면을 만질 때마다 버튼 숨김 3초를 처음부터 다시 센다.
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _controls.touched(),
        child: landscape ? _buildLandscape() : _buildPortrait(),
      ),
    );
  }

  /// 세로 (SCREENS S2 세로): 위 줄 / 영상 / 시간·막대 / 1줄 크게 / 2줄.
  /// 버튼을 숨겨도 자리는 그대로 둔다 — 영상이 커졌다 작아졌다 하면 눈이 피곤해서.
  Widget _buildPortrait() {
    final bool visible = _controls.visible;
    return SafeArea(
      child: Column(
        children: [
          _Hideable(visible: visible, onShow: _controls.show, child: _topRow()),
          Expanded(child: _videoArea(landscape: false)),
          _Hideable(
            visible: visible,
            onShow: _controls.show,
            child: Column(
              children: [
                _TimeRow(service: _service),
                _ProgressBar(
                  service: _service,
                  loop: _loop,
                  onSeek: _seekToPosition,
                  onHold: _controls.hold,
                  onRelease: _controls.release,
                ),
                _SeekRow(
                  service: _service,
                  stepSeconds: _stepSeconds,
                  onSeek: _seekStep,
                ),
                // 2줄: [속도] [자막] [A-B] [간격]. 좁은 폰에서 넘치지 않게 필요하면 살짝 줄인다.
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: _spaced([
                        _speedPill(),
                        _subtitlePill(),
                        _loopPill(),
                        _stepPill(),
                      ]),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 가로 (SCREENS S2 가로): 영상이 화면 가득, 위 줄과 아래 줄은 영상 위에 겹쳐 그린다.
  Widget _buildLandscape() {
    final bool visible = _controls.visible;
    return Stack(
      fit: StackFit.expand,
      children: [
        _videoArea(landscape: true),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: _Hideable(
            visible: visible,
            // 가로에선 숨겨진 자리 누르기가 영상 칸으로 그대로 가서 "보이기"가 된다.
            child: _Shade(
              fromTop: true,
              child: SafeArea(bottom: false, child: _topRow()),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _Hideable(
            visible: visible,
            child: _Shade(
              fromTop: false,
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ProgressBar(
                      service: _service,
                      loop: _loop,
                      onSeek: _seekToPosition,
                      onHold: _controls.hold,
                      onRelease: _controls.release,
                      inlineTimes: true,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ..._spaced([_speedPill(), _subtitlePill()]),
                            _SeekRow(
                              service: _service,
                              stepSeconds: _stepSeconds,
                              onSeek: _seekStep,
                            ),
                            ..._spaced([_loopPill(), _stepPill()]),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 가로에서 아래 버튼 묶음의 대략 높이 — 버튼이 보일 때 자막을 이만큼 올린다 (F5-9).
  static const double _landscapeControlsHeight = 130;

  /// 영상 칸: 영상 · 자막 · 한 번/두 번 누르기 · 숨김 중 작은 표시 · 잠깐 표시 · 못 열었을 때 안내.
  Widget _videoArea({required bool landscape}) {
    final bool visible = _controls.visible;
    return Stack(
      fit: StackFit.expand,
      children: [
        Video(
          controller: _service.videoController,
          // media_kit 기본 조작 버튼은 끈다. 기본 버튼에는 두 번 톡톡 10초 이동 같은
          // 우리 규칙(D-004·D-008)과 다른 동작이 들어 있어서, 버튼은 직접 만든다.
          controls: NoVideoControls,
          // media_kit이 스스로 그리는 자막은 끈다. 자막은 앱이 직접 그린다 (D-012) —
          // 둘 다 켜 두면 영상 안 자막(MKV)이 있을 때 자막이 두 번 겹쳐 보인다.
          subtitleViewConfiguration: const SubtitleViewConfiguration(
            visible: false,
          ),
          // 아래 셋은 media_kit 기본값과 같지만, 라이브러리가 바뀌어도 우리 규칙이 유지되게 직접 적는다.
          // 재생 중 화면 꺼짐 방지 (F3-5) — 일시정지하면 다시 꺼질 수 있다.
          wakelock: true,
          // 다른 앱으로 나가면 일시정지, 돌아오면 그 자리에서 멈춘 채 (F3-7).
          pauseUponEnteringBackgroundMode: true,
          resumeUponEnteringForegroundMode: false,
        ),
        // 자막: 영상 칸 맨 아래 가운데. 세로에선 영상 칸 안에만 그리므로 버튼과 안 겹치고,
        // 가로에선 버튼이 보이는 동안 버튼 위로 올린다 (F5-9).
        // 자막 판이 열린 동안에는 영상 칸 **맨 위**로 옮긴다 — 판(화면 아래 절반)이
        // 자막을 가리면 싱크를 맞추면서 자막을 볼 수 없어서 (가상 폰에서 확인, 2026-12-12).
        if (_subtitles.enabled && _subtitles.track != null)
          AnimatedPositioned(
            duration: const Duration(milliseconds: 200),
            left: 16,
            right: 16,
            top: _subtitlePanelOpen ? 12 : null,
            bottom: _subtitlePanelOpen
                ? null
                : (landscape && visible ? _landscapeControlsHeight : 12),
            child: Center(
              child: _usingEmbedded
                  // 영상 안 자막: 엔진이 주는 지금 글자를 같은 모양으로 그린다 (싱크는 엔진이).
                  ? EngineSubtitleLayer(
                      textStream: _service.embeddedTextStream,
                      initialText: _service.embeddedText,
                      size: _subtitles.size,
                    )
                  : SubtitleLayer(
                      track: _subtitles.track!,
                      positionStream: _service.positionStream,
                      initialPosition: _service.position,
                      offset: _subtitles.offset,
                      size: _subtitles.size,
                    ),
            ),
          ),
        _VideoTapZones(onSeek: _seekStep, onTap: _controls.tap),
        // 버튼을 숨겨도 남는 작은 표시: 1배가 아닌 속도, 반복 중 (UIUX 5장·원칙 2).
        if (!visible && (_speed != 1.0 || _loop.enabled))
          Positioned(
            top: landscape ? 16 : 8,
            right: landscape ? 24 : 8,
            child: _HiddenBadges(
              speed: _speed == 1.0 ? null : formatSpeed(_speed),
              looping: _loop.enabled,
            ),
          ),
        if (_flash != null) Center(child: _Flash(text: _flash!)),
        // 못 열었으면 영상 칸 전체를 덮는 안내 (F2-5). 두 번 톡톡도 막는다.
        if (_failure != null) _FailureNotice(failure: _failure!),
      ],
    );
  }

  Widget _topRow() => _TopRow(
    title: widget.title,
    subtitlesOn: _subtitles.enabled,
    onToggleSubtitles: _toggleSubtitles,
    onMenu: _openMenu,
  );

  Widget _speedPill() => _PillButton(
    label: formatSpeed(_speed),
    // 1배가 아니면 노란 채움 — "지금 빠르게 듣는 중"이 늘 보이게 (UIUX 원칙 2·8장).
    highlighted: _speed != 1.0,
    onPressed: _cycleSpeed,
    onLongPress: _pickSpeed,
  );

  Widget _subtitlePill() => _PillButton(
    // 싱크가 0이 아니면 값을 늘 보여 준다 (F6-4): `자막 +1.2초`.
    label: _subtitles.offset == Duration.zero
        ? '자막'
        : '자막 ${formatSubtitleOffset(_subtitles.offset)}',
    onPressed: _openSubtitlePanel,
  );

  Widget _loopPill() => _PillButton(
    label: _loopLabel,
    // 반복 중이면 노란 채움 (D-013).
    highlighted: _loop.enabled,
    onPressed: _quickLoop,
    onLongPress: _openLoopPanel,
  );

  Widget _stepPill() =>
      _PillButton(label: '간격 $_stepSeconds초', onPressed: _pickStep);

  /// 버튼 사이에 8dp 띄우기.
  static List<Widget> _spaced(List<Widget> items) => [
    for (int i = 0; i < items.length; i++) ...[
      if (i > 0) const SizedBox(width: 8),
      items[i],
    ],
  ];
}

/// 숨길 수 있는 버튼 묶음. 숨기면 흐려지며 사라지고 눌리지 않는다.
/// [onShow]가 있으면, 숨겨진 자리를 누를 때 버튼을 보이기만 한다 (D-013: 숨겨진 버튼이 눌리지 않게).
class _Hideable extends StatelessWidget {
  const _Hideable({required this.visible, required this.child, this.onShow});

  final bool visible;
  final Widget child;
  final VoidCallback? onShow;

  @override
  Widget build(BuildContext context) {
    final Widget faded = AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 200),
      child: IgnorePointer(ignoring: !visible, child: child),
    );
    if (onShow == null) return faded;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: visible ? null : onShow,
      child: faded,
    );
  }
}

/// 가로 화면에서 영상 위 버튼 뒤에 까는 어둑한 그림자 — 밝은 장면에서도 흰 글자가 보이게.
class _Shade extends StatelessWidget {
  const _Shade({required this.fromTop, required this.child});

  final bool fromTop;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: fromTop ? Alignment.topCenter : Alignment.bottomCenter,
          end: fromTop ? Alignment.bottomCenter : Alignment.topCenter,
          colors: const [Color(0xCC000000), Color(0x00000000)],
        ),
      ),
      child: child,
    );
  }
}

/// 버튼이 숨겨진 동안 영상 오른쪽 위의 작은 표시: `1.5배`, 반복 중 🔁.
class _HiddenBadges extends StatelessWidget {
  const _HiddenBadges({required this.speed, required this.looping});

  final String? speed;
  final bool looping;

  @override
  Widget build(BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.primary;
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (speed != null)
              Text(speed!, style: TextStyle(color: accent, fontSize: 14)),
            if (speed != null && looping) const SizedBox(width: 8),
            if (looping) Icon(Icons.repeat, color: accent, size: 18),
          ],
        ),
      ),
    );
  }
}

/// 위 줄: ← · 파일 이름 · [CC 자막 켜짐] (SCREENS S2 위 줄).
/// ⋮(자막 파일·설정)는 아직 없다 — 자막 파일은 [자막] 판에서 고른다.
class _TopRow extends StatelessWidget {
  const _TopRow({
    required this.title,
    required this.subtitlesOn,
    required this.onToggleSubtitles,
    required this.onMenu,
  });

  final String title;
  final bool subtitlesOn;
  final VoidCallback onToggleSubtitles;

  /// ⋮ 메뉴 (자막 파일 고르기 · 영상 안 자막 · 설정).
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
      child: Row(
        children: [
          // ← 홈으로 (위치는 화면이 닫힐 때 저장된다). 폰의 뒤로 가기와 같다.
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            tooltip: '홈으로',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 16),
            ),
          ),
          const SizedBox(width: 8),
          // 켜짐 = 강조색으로 채움, 꺼짐 = 테두리만 (UIUX 2장 상태 표시).
          OutlinedButton(
            onPressed: onToggleSubtitles,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
              backgroundColor: subtitlesOn ? accent : null,
              foregroundColor: subtitlesOn ? Colors.black : Colors.white,
              side: BorderSide(color: subtitlesOn ? accent : Colors.white38),
            ),
            child: Text(
              subtitlesOn ? 'CC 자막 켜짐' : 'CC 자막 꺼짐',
              style: const TextStyle(fontSize: 15),
            ),
          ),
          // ⋮ 메뉴 (SCREENS S2 위 줄).
          IconButton(
            onPressed: onMenu,
            icon: const Icon(Icons.more_vert, color: Colors.white),
            tooltip: '메뉴',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          ),
        ],
      ),
    );
  }
}

/// 화면 가운데 잠깐 표시 (UIUX 4장). 손가락 입력은 막지 않는다.
class _Flash extends StatelessWidget {
  const _Flash({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          text,
          style: const TextStyle(color: Colors.white, fontSize: 22),
        ),
      ),
    );
  }
}

/// 영상 칸 손가락 입력 (UIUX 6장):
/// - 한 번 누르기 = 조작 버튼 보이기/숨기기 (F3-6)
/// - 왼쪽 절반 두 번 톡톡 = 되감기, 오른쪽 절반 = 앞으로 (F4-7, D-008)
///
/// 밀기·길게 누르기 같은 다른 제스처는 일부러 넣지 않는다 (D-008).
/// 한 번 누르기는 두 번 톡톡이 아닌지 확인하느라 약 0.3초 늦게 반응한다.
class _VideoTapZones extends StatelessWidget {
  const _VideoTapZones({required this.onSeek, required this.onTap});

  final void Function({required bool forward}) onSeek;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            onDoubleTap: () => onSeek(forward: false),
          ),
        ),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            onDoubleTap: () => onSeek(forward: true),
          ),
        ),
      ],
    );
  }
}

/// 지금 위치 / 전체 길이 (0.1초 단위, UIUX 1장).
class _TimeRow extends StatelessWidget {
  const _TimeRow({required this.service});

  final PlayerService service;

  @override
  Widget build(BuildContext context) {
    // 시간 숫자는 폭이 같은 숫자로 — 숫자가 바뀔 때 글자가 좌우로 흔들리지 않게 (UIUX 1장).
    const TextStyle timeStyle = TextStyle(
      color: Colors.white,
      fontSize: 18,
      fontFeatures: [FontFeature.tabularFigures()],
    );

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: StreamBuilder<Duration>(
        stream: service.positionStream,
        initialData: service.position,
        builder: (context, snapshot) {
          final Duration total = service.duration;
          final Duration position = snapshot.data ?? Duration.zero;
          return Text(
            '${formatPlayTime(position, total: total)} / '
            '${formatPlayTime(total, total: total)}',
            style: timeStyle,
          );
        },
      ),
    );
  }
}

/// ⟲ n초   ▶‖   n초 ⟳  (SCREENS S2 세로 1줄, 버튼 64dp 이상 — UIUX 2장).
class _SeekRow extends StatelessWidget {
  const _SeekRow({
    required this.service,
    required this.stepSeconds,
    required this.onSeek,
  });

  final PlayerService service;
  final int stepSeconds;
  final void Function({required bool forward}) onSeek;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _SeekButton(
            forward: false,
            stepSeconds: stepSeconds,
            onPressed: () => onSeek(forward: false),
          ),
          const SizedBox(width: 24),
          StreamBuilder<bool>(
            stream: service.playingStream,
            initialData: service.isPlaying,
            builder: (context, snapshot) {
              final bool playing = snapshot.data ?? false;
              return IconButton(
                iconSize: 48,
                constraints: const BoxConstraints(minWidth: 64, minHeight: 64),
                color: Colors.white,
                onPressed: service.playOrPause,
                icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                tooltip: playing ? '일시정지' : '재생',
              );
            },
          ),
          const SizedBox(width: 24),
          _SeekButton(
            forward: true,
            stepSeconds: stepSeconds,
            onPressed: () => onSeek(forward: true),
          ),
        ],
      ),
    );
  }
}

/// 되감기·앞으로 버튼. 버튼에 지금 간격이 늘 보인다 (F4-1, UIUX 1-2).
class _SeekButton extends StatelessWidget {
  const _SeekButton({
    required this.forward,
    required this.stepSeconds,
    required this.onPressed,
  });

  final bool forward;
  final int stepSeconds;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    // 앞으로 아이콘은 되감기 아이콘을 좌우로 뒤집어 쓴다 (모양을 맞추려고).
    final Widget icon = Transform.flip(
      flipX: forward,
      child: const Icon(Icons.replay, size: 32, color: Colors.white),
    );
    final Widget label = Text(
      '$stepSeconds초',
      style: const TextStyle(color: Colors.white, fontSize: 18),
    );
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 96, minHeight: 64),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: forward
              ? [label, const SizedBox(width: 6), icon]
              : [icon, const SizedBox(width: 6), label],
        ),
      ),
    );
  }
}

/// 작은 알약 모양 버튼 (예: [간격 1초]). 48dp 이상 (UIUX 2장).
class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.label,
    required this.onPressed,
    this.onLongPress,
    this.highlighted = false,
  });

  final String label;
  final VoidCallback onPressed;
  final VoidCallback? onLongPress;

  /// 켜진 상태(1배가 아닌 속도 등)면 강조색으로 채운다 (UIUX 8장, D-013).
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.primary;
    return OutlinedButton(
      onPressed: onPressed,
      onLongPress: onLongPress,
      style: OutlinedButton.styleFrom(
        foregroundColor: highlighted ? Colors.black : Colors.white,
        backgroundColor: highlighted ? accent : null,
        minimumSize: const Size(80, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        side: BorderSide(color: highlighted ? accent : Colors.white38),
      ),
      child: Text(label, style: const TextStyle(fontSize: 16)),
    );
  }
}

/// S2-c 이동 간격 고르기: 1~10초, 누르면 바로 적용·닫힘, 지금 값은 강조색 (SCREENS S2-c).
class _StepPicker extends StatelessWidget {
  const _StepPicker({required this.current});

  final int current;

  @override
  Widget build(BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.primary;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '이동 간격',
              style: TextStyle(color: Colors.white, fontSize: 18),
            ),
            const SizedBox(height: 12),
            // 한 줄에 5개씩 두 줄 (SCREENS S2-c): 버튼 5개 + 사이 4칸 너비로 고정.
            SizedBox(
              width: 56 * 5 + 8 * 4,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (int sec = 1; sec <= 10; sec++)
                    SizedBox(
                      width: 56,
                      height: 56,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(sec),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          backgroundColor: sec == current ? accent : null,
                          foregroundColor: sec == current
                              ? Colors.black
                              : Colors.white,
                          side: BorderSide(
                            color: sec == current ? accent : Colors.white38,
                          ),
                        ),
                        child: Text(
                          '$sec',
                          style: const TextStyle(fontSize: 18),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Text('초', style: TextStyle(color: Colors.white70)),
          ],
        ),
      ),
    );
  }
}

/// S2-d 속도 고르기: 1·1.5·2·2.5·3배 한 줄, 누르면 바로 적용·닫힘, 지금 값은 강조색.
class _SpeedPicker extends StatelessWidget {
  const _SpeedPicker({required this.current});

  final double current;

  @override
  Widget build(BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.primary;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '재생 속도',
              style: TextStyle(color: Colors.white, fontSize: 18),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final double s in kPlaybackSpeeds)
                  SizedBox(
                    width: 68,
                    height: 56,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(s),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        backgroundColor: s == current ? accent : null,
                        foregroundColor: s == current
                            ? Colors.black
                            : Colors.white,
                        side: BorderSide(
                          color: s == current ? accent : Colors.white38,
                        ),
                      ),
                      child: Text(
                        formatSpeed(s),
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 진행 막대 (SCREENS S2): 본 자리 + **A~B 구간을 노란 띠로** (F7-8).
///
/// **끌어서 이동** (F3-2): 막대를 손가락으로 끄는 동안 그 시각을 0.1초 단위로 크게 보여 주고,
/// 놓으면 그 자리로 정확 이동한다. 한 번 톡 누르기는 아무것도 안 한다 — 실수로 튀지 않게.
/// [inlineTimes]면 막대 양옆에 지금 시간·전체 시간을 둔다 (가로 화면).
class _ProgressBar extends StatefulWidget {
  const _ProgressBar({
    required this.service,
    required this.loop,
    required this.onSeek,
    required this.onHold,
    required this.onRelease,
    this.inlineTimes = false,
  });

  final PlayerService service;
  final AbLoop loop;
  final ValueChanged<Duration> onSeek;

  /// 끌기 시작·끝 — 끄는 동안 버튼이 숨지 않게 (F3-6).
  final VoidCallback onHold;
  final VoidCallback onRelease;
  final bool inlineTimes;

  @override
  State<_ProgressBar> createState() => _ProgressBarState();
}

class _ProgressBarState extends State<_ProgressBar> {
  /// 끄는 중인 시각. 끌지 않으면 null.
  Duration? _drag;

  /// 놓은 직후 잠깐 점을 놓은 자리에 붙잡아 둔다 — 엔진이 도착하기 전 옛 위치가 와서
  /// 점이 뒤로 튀었다 돌아오는 게 보이지 않게.
  Duration? _held;
  DateTime? _heldUntil;

  Duration _at(double dx, double width) {
    final Duration total = widget.service.duration;
    if (total <= Duration.zero || width <= 0) return Duration.zero;
    final double r = (dx / width).clamp(0.0, 1.0);
    final int ms = (total.inMilliseconds * r).round();
    return Duration(milliseconds: ms - ms % 100); // 0.1초 단위로 보여 주고 그리로 간다
  }

  Duration _shown(Duration playing) {
    final Duration? drag = _drag;
    if (drag != null) return drag;
    final Duration? held = _held;
    final DateTime? until = _heldUntil;
    if (held != null && until != null && DateTime.now().isBefore(until)) {
      if ((playing - held).inMilliseconds.abs() > 300) return held;
    }
    return playing;
  }

  static const TextStyle _timeStyle = TextStyle(
    color: Colors.white,
    fontSize: 15,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  @override
  Widget build(BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.primary;
    final PlayerService service = widget.service;
    return StreamBuilder<Duration>(
      stream: service.positionStream,
      initialData: service.position,
      builder: (context, snapshot) {
        final Duration total = service.duration;
        final Duration shown = _shown(snapshot.data ?? Duration.zero);
        final Widget bar = LayoutBuilder(
          builder: (context, constraints) {
            final double width = constraints.maxWidth;
            final double x = total <= Duration.zero
                ? 0
                : (shown.inMilliseconds / total.inMilliseconds).clamp(
                        0.0,
                        1.0,
                      ) *
                      width;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: total <= Duration.zero
                  ? null
                  : (d) {
                      widget.onHold(); // 끄는 동안은 버튼을 숨기지 않는다 (F3-6)
                      setState(() => _drag = _at(d.localPosition.dx, width));
                    },
              onHorizontalDragUpdate: (d) {
                if (_drag == null) return;
                setState(() => _drag = _at(d.localPosition.dx, width));
              },
              onHorizontalDragEnd: (_) {
                final Duration? target = _drag;
                if (target == null) return;
                widget.onRelease();
                setState(() {
                  _drag = null;
                  _held = target;
                  _heldUntil = DateTime.now().add(const Duration(seconds: 1));
                });
                widget.onSeek(target);
              },
              onHorizontalDragCancel: () {
                if (_drag == null) return;
                widget.onRelease();
                setState(() => _drag = null);
              },
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // 손가락으로 잡기 쉽게 누르는 자리는 막대보다 두껍게 (40dp).
                  CustomPaint(
                    size: Size(width, 40),
                    painter: _ProgressPainter(
                      position: shown,
                      total: total,
                      a: widget.loop.a,
                      b: widget.loop.b,
                      loopOn: widget.loop.enabled,
                      accent: accent,
                      dragging: _drag != null,
                    ),
                  ),
                  // 끄는 동안: 손가락 위에 그 시각을 크게 (0.1초 단위).
                  if (_drag != null)
                    Positioned(
                      left: (x - 70).clamp(
                        0.0,
                        (width - 140).clamp(0.0, width),
                      ),
                      bottom: 40,
                      child: IgnorePointer(
                        child: Container(
                          width: 140,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            // 불투명 — 아래 시간 글자와 겹쳐 읽기 어렵지 않게.
                            color: Colors.black,
                            border: Border.all(color: Colors.white38),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            formatPlayTime(_drag!, total: total),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );
        if (!widget.inlineTimes) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: bar,
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text(formatPlayTime(shown, total: total), style: _timeStyle),
              const SizedBox(width: 12),
              Expanded(child: bar),
              const SizedBox(width: 12),
              Text(formatPlayTime(total, total: total), style: _timeStyle),
            ],
          ),
        );
      },
    );
  }
}

class _ProgressPainter extends CustomPainter {
  _ProgressPainter({
    required this.position,
    required this.total,
    required this.a,
    required this.b,
    required this.loopOn,
    required this.accent,
    this.dragging = false,
  });

  final Duration position;
  final Duration total;
  final Duration? a;
  final Duration? b;
  final bool loopOn;
  final Color accent;

  /// 끄는 중이면 점을 크게 — 잡고 있다는 게 보이게.
  final bool dragging;

  @override
  void paint(Canvas canvas, Size size) {
    final double mid = size.height / 2;
    final Paint track = Paint()
      ..color = Colors.white24
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, mid), Offset(size.width, mid), track);
    if (total <= Duration.zero) return;

    double x(Duration d) =>
        (d.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0) * size.width;

    // A~B 띠: 반복 중이면 진한 노랑, 꺼져 있으면 흐린 노랑. A만 있으면 A에 세로 표시만.
    final Duration? start = a;
    final Duration? end = b;
    if (start != null && end != null) {
      final Paint band = Paint()
        ..color = loopOn ? accent : accent.withValues(alpha: 0.4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(x(start), mid - 6, x(end), mid + 6),
          const Radius.circular(3),
        ),
        band,
      );
    } else if (start != null) {
      final Paint mark = Paint()
        ..color = accent
        ..strokeWidth = 3;
      canvas.drawLine(
        Offset(x(start), mid - 7),
        Offset(x(start), mid + 7),
        mark,
      );
    }

    // 지금 위치: 흰 점 (끄는 중이면 크게).
    canvas.drawCircle(
      Offset(x(position), mid),
      dragging ? 10 : 6,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_ProgressPainter old) =>
      old.position != position ||
      old.total != total ||
      old.a != a ||
      old.b != b ||
      old.loopOn != loopOn ||
      old.accent != accent ||
      old.dragging != dragging;
}

/// 영상을 못 열었을 때 영상 칸 가운데 안내 (F2-5): 큰 글자 이유 + 작은 글자 설명 + [홈으로].
class _FailureNotice extends StatelessWidget {
  const _FailureNotice({required this.failure});

  final OpenFailure failure;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.white54, size: 48),
              const SizedBox(height: 16),
              Text(
                failure.title,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 20),
              ),
              const SizedBox(height: 8),
              Text(
                failure.detail,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 15),
              ),
              const SizedBox(height: 24),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(120, 48),
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white38),
                ),
                child: const Text('홈으로', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ⋮ 메뉴 판. 고르면 할 일을 돌려주고 닫힌다 — 할 일은 판이 닫힌 뒤 재생 화면이 한다.
class _MenuSheet extends StatelessWidget {
  const _MenuSheet({
    required this.embeddedLabels,
    required this.currentEmbedded,
    required this.onPickFile,
    required this.onEmbedded,
    required this.onSettings,
  });

  /// 영상 안 자막 트랙 이름들. 없으면 그 칸을 안 보인다.
  final List<String> embeddedLabels;

  /// 지금 쓰는 영상 안 자막 번호 (파일 자막·자막 없음이면 null).
  final int? currentEmbedded;
  final VoidCallback onPickFile;
  final ValueChanged<int> onEmbedded;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.primary;
    void choose(VoidCallback action) => Navigator.of(context).pop(action);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              leading: const Icon(
                Icons.subtitles_outlined,
                color: Colors.white,
              ),
              title: const Text(
                '자막 파일 고르기',
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
              subtitle: const Text(
                'SMI · SRT · ASS · SSA · VTT · SUB · TXT',
                style: TextStyle(color: Colors.white54),
              ),
              onTap: () => choose(onPickFile),
            ),
            if (embeddedLabels.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text(
                  '영상 안 자막',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (int i = 0; i < embeddedLabels.length; i++)
                      OutlinedButton(
                        onPressed: () => choose(() => onEmbedded(i)),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          backgroundColor: i == currentEmbedded ? accent : null,
                          foregroundColor: i == currentEmbedded
                              ? Colors.black
                              : Colors.white,
                          side: BorderSide(
                            color: i == currentEmbedded
                                ? accent
                                : Colors.white38,
                          ),
                        ),
                        child: Text(embeddedLabels[i]),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            ListTile(
              leading: const Icon(Icons.settings, color: Colors.white),
              title: const Text(
                '설정',
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
              onTap: () => choose(onSettings),
            ),
          ],
        ),
      ),
    );
  }
}
