import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:flutter/services.dart';

import '../../common/playback_speed.dart';
import '../../common/recent_videos.dart';
import '../../common/saved_settings.dart';
import '../../common/time_format.dart';
import '../../services/file_service.dart';
import '../../services/player_service.dart';
import '../../services/settings_store.dart';
import 'loop/ab_loop.dart';
import 'loop/loop_panel.dart';
import 'open_failure.dart';
import 'subtitles/sample_subtitle.dart';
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
  /// TODO(F5-2): 영상 옆 같은 이름 자막 자동 불러오기.
  String? _subtitleName;
  String? _subtitleUri;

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
    if (result == OpenResult.opened || !mounted) return;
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
    HapticFeedback.lightImpact();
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
    await showLoopPanel(
      context: context,
      loop: () => _loop,
      position: () => _service.position,
      duration: () => _service.duration,
      onChanged: _setLoop,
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
      final List<SubtitleTrack> tracks = const SubtitleLoader().load(
        bytes,
        fileName: name ?? '',
      );
      return tracks.isEmpty ? null : tracks;
    } on Exception {
      return null;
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
        loop: _loop,
      ),
    );
  }

  /// 앱 전체 값 저장 (F9-3).
  void _saveAppPrefs() {
    widget.store.saveApp(
      AppPrefs(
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
    _service.dispose();
    super.dispose();
  }

  /// 되감기·앞으로 — 버튼과 두 번 톡톡이 모두 여기로 온다 (D-008: 둘은 똑같이 동작).
  void _seekStep({required bool forward}) {
    // 누름 반응: 아주 짧은 진동 — 화면을 안 봐도 눌렸는지 알게 (UIUX 2장, D-013).
    // TODO(F9·S3): 설정에서 진동 끄기.
    HapticFeedback.lightImpact();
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
    _saveVideoPrefs();
  }

  /// [CC] 한 번 = 자막 켜기/끄기 바로 (판 안 열림, F5-1).
  void _toggleSubtitles() {
    HapticFeedback.lightImpact();
    _setSubtitles(_subtitles.toggled());
  }

  /// 자막 판이 열려 있는지 — 열린 동안 자막을 위로 옮긴다.
  bool _subtitlePanelOpen = false;

  Future<void> _openSubtitlePanel() async {
    setState(() => _subtitlePanelOpen = true);
    await showSubtitlePanel(
      context: context,
      settings: () => _subtitles,
      onChanged: _setSubtitles,
      fileName: () => _subtitleName,
      onPickFile: _pickSubtitleFile,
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
    HapticFeedback.lightImpact();
    _setSpeed(nextSpeed(_speed));
  }

  /// [속도] 길게 누르기 = S2-d 속도 고르기.
  Future<void> _pickSpeed() async {
    final double? picked = await showModalBottomSheet<double>(
      context: context,
      backgroundColor: const Color(0xFF202020),
      builder: (context) => _SpeedPicker(current: _speed),
    );
    if (picked != null && picked != _speed) _setSpeed(picked);
  }

  Future<void> _pickStep() async {
    final int? picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: const Color(0xFF202020),
      builder: (context) => _StepPicker(current: _stepSeconds),
    );
    if (picked != null) {
      setState(() => _stepSeconds = picked);
      _saveAppPrefs();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 재생 화면 바탕은 검정 (UIUX 8장).
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            _TopRow(
              title: widget.title,
              subtitlesOn: _subtitles.enabled,
              onToggleSubtitles: _toggleSubtitles,
            ),
            Expanded(
              child: Stack(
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
                  ),
                  // 자막: 영상 칸 맨 아래 가운데. 영상 칸 안에만 그리므로
                  // 아래쪽 조작 버튼과 겹치지 않는다 (F5-9).
                  // 자막 판이 열린 동안에는 영상 칸 **맨 위**로 옮긴다 — 판(화면 아래 절반)이
                  // 자막을 가리면 싱크를 맞추면서 자막을 볼 수 없어서 (가상 폰에서 확인, 2026-12-12).
                  if (_subtitles.enabled && _subtitles.track != null)
                    Positioned(
                      left: 16,
                      right: 16,
                      top: _subtitlePanelOpen ? 12 : null,
                      bottom: _subtitlePanelOpen ? null : 12,
                      child: Center(
                        child: SubtitleLayer(
                          track: _subtitles.track!,
                          positionStream: _service.positionStream,
                          initialPosition: _service.position,
                          offset: _subtitles.offset,
                          size: _subtitles.size,
                        ),
                      ),
                    ),
                  _DoubleTapZones(onSeek: _seekStep),
                  if (_flash != null) Center(child: _Flash(text: _flash!)),
                  // 못 열었으면 영상 칸 전체를 덮는 안내 (F2-5). 두 번 톡톡도 막는다.
                  if (_failure != null) _FailureNotice(failure: _failure!),
                ],
              ),
            ),
            _TimeRow(service: _service),
            // 진행 막대 + A~B 구간 색 (F7-8). 지금은 보기만 — 끌어서 이동은 F3-2에서.
            _ProgressBar(service: _service, loop: _loop),
            _SeekRow(
              service: _service,
              stepSeconds: _stepSeconds,
              onSeek: _seekStep,
            ),
            // 세로 2줄 (SCREENS S2 세로): [속도] [자막] [A-B] [간격].
            // 좁은 폰에서 넘치지 않게 줄 전체를 필요하면 살짝 줄인다.
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _PillButton(
                      label: formatSpeed(_speed),
                      // 1배가 아니면 노란 채움 — "지금 빠르게 듣는 중"이 늘 보이게 (UIUX 원칙 2·8장).
                      highlighted: _speed != 1.0,
                      onPressed: _cycleSpeed,
                      onLongPress: _pickSpeed,
                    ),
                    const SizedBox(width: 8),
                    _PillButton(
                      // 싱크가 0이 아니면 값을 늘 보여 준다 (F6-4): `자막 +1.2초`.
                      label: _subtitles.offset == Duration.zero
                          ? '자막'
                          : '자막 ${formatSubtitleOffset(_subtitles.offset)}',
                      onPressed: _openSubtitlePanel,
                    ),
                    const SizedBox(width: 8),
                    _PillButton(
                      label: _loopLabel,
                      // 반복 중이면 노란 채움 (D-013).
                      highlighted: _loop.enabled,
                      onPressed: _quickLoop,
                      onLongPress: _openLoopPanel,
                    ),
                    const SizedBox(width: 8),
                    _PillButton(
                      label: '간격 $_stepSeconds초',
                      onPressed: _pickStep,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 위 줄: 파일 이름 · [CC 자막 켜짐] (SCREENS S2 위 줄).
/// ←(홈)과 ⋮(자막 파일·설정)는 아직 없다 — 지금은 폰의 뒤로 가기로 홈에 돌아간다.
class _TopRow extends StatelessWidget {
  const _TopRow({
    required this.title,
    required this.subtitlesOn,
    required this.onToggleSubtitles,
  });

  final String title;
  final bool subtitlesOn;
  final VoidCallback onToggleSubtitles;

  @override
  Widget build(BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      child: Row(
        children: [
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

/// 영상 위 왼쪽 절반 = 되감기, 오른쪽 절반 = 앞으로 (두 번 톡톡, F4-7, D-008).
///
/// 밀기·길게 누르기 같은 다른 제스처는 일부러 넣지 않는다 (D-008).
/// 한 번 누르기(버튼 보이기/숨기기)는 F3에서 추가한다.
class _DoubleTapZones extends StatelessWidget {
  const _DoubleTapZones({required this.onSeek});

  final void Function({required bool forward}) onSeek;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onDoubleTap: () => onSeek(forward: false),
          ),
        ),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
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

/// 진행 막대 (SCREENS S2): 본 부분 + **A~B 구간을 노란 띠로** (F7-8).
/// 지금은 보기만 한다 — 끌어서 정확 이동(F3-2)은 다음에. 손가락 입력을 받지 않는다.
class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.service, required this.loop});

  final PlayerService service;
  final AbLoop loop;

  @override
  Widget build(BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 2),
      child: StreamBuilder<Duration>(
        stream: service.positionStream,
        initialData: service.position,
        builder: (context, snapshot) => CustomPaint(
          size: const Size(double.infinity, 14),
          painter: _ProgressPainter(
            position: snapshot.data ?? Duration.zero,
            total: service.duration,
            a: loop.a,
            b: loop.b,
            loopOn: loop.enabled,
            accent: accent,
          ),
        ),
      ),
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
  });

  final Duration position;
  final Duration total;
  final Duration? a;
  final Duration? b;
  final bool loopOn;
  final Color accent;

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

    // 지금 위치: 흰 점.
    canvas.drawCircle(
      Offset(x(position), mid),
      6,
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
      old.accent != accent;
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
