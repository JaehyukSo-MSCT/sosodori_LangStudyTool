import 'dart:async';

import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../features/player/seek/seek_target.dart';
import '../features/player/subtitles/embedded_subtitle.dart';

/// 재생 엔진(media_kit → mpv)을 감싸는 **단 하나의 창구**.
///
/// 화면은 media_kit을 직접 부르지 않고 반드시 이 클래스를 거친다 (ARCHITECTURE 1장).
/// 이유: "정확 탐색만 쓴다"(D-004) 같은 규칙을 한 곳에서 지키기 위해서다.
/// 화면 여기저기서 엔진을 직접 부르면 언젠가 빠른(키프레임) 탐색이 섞여 들어간다.
class PlayerService {
  PlayerService() {
    _player = Player();
    // 재생 위치가 들어올 때마다 "이동 목표에 도착했는지" 알려 준다 (목표 위치 누적, D-004).
    _positionSub = _player.stream.position.listen(_seekTarget.onPosition);
    videoController = VideoController(
      _player,
      configuration: kUseEmulatorVideoOutput
          ? const VideoControllerConfiguration(
              vo: 'mediacodec_embed',
              hwdec: 'mediacodec',
            )
          : const VideoControllerConfiguration(),
    );
  }

  /// 가상 폰(에뮬레이터)에서 실행할 때만 켜는 영상 출력 방식.
  ///
  /// 왜: 안드로이드 에뮬레이터의 GPU 흉내(gfxstream)는 mpv의 기본 출력(`vo=gpu`)과
  /// 맞지 않아 소리·시간은 흐르는데 **화면만 까맣게** 나온다 (EGL_BAD_ATTRIBUTE, 2026-12-11 확인).
  /// `mediacodec_embed`는 영상 해독기가 화면에 바로 그려서 GPU 흉내를 거치지 않는다.
  /// 실제 폰에서는 라이브러리 기본값(`vo=gpu`)이 더 검증돼 있으므로 건드리지 않는다.
  ///
  /// 켜는 법: `flutter run --dart-define=LST_EMULATOR=true`
  static const bool kUseEmulatorVideoOutput = bool.fromEnvironment(
    'LST_EMULATOR',
  );

  late final Player _player;
  late final StreamSubscription<Duration> _positionSub;

  /// 화면의 `Video` 위젯이 영상을 그릴 때 쓰는 연결 고리.
  late final VideoController videoController;

  bool _configured = false;

  /// 엔진 설정을 한 번 적용한다 (F1-3).
  ///
  /// media_kit 1.2.6은 안드로이드에서 이미 `hr-seek=yes`를 기본으로 켜지만,
  /// 라이브러리 버전이 바뀌거나 아이폰에서 기본값이 다를 수 있어 **우리가 직접 다시 건다.**
  /// - `hr-seek=yes`: 모든 이동을 정확 탐색으로 (키프레임으로 튀지 않음, D-004)
  /// - `hr-seek-framedrop=no`: 정확 탐색 중 프레임을 건너뛰지 않아 도착 장면이 정확
  /// - `audio-pitch-correction=yes`: 빠르게 틀어도 목소리 높이 그대로 (F8-2). mpv 기본값도 켜짐이지만
  ///   같은 이유로 직접 건다.
  Future<void> _ensureConfigured() async {
    if (_configured) return;
    final platform = _player.platform;
    if (platform is NativePlayer) {
      await platform.setProperty('hr-seek', 'yes');
      await platform.setProperty('hr-seek-framedrop', 'no');
      await platform.setProperty('audio-pitch-correction', 'yes');
    }
    _configured = true;
  }

  /// 영상을 열고 바로 재생한다. [start]가 있으면 거기부터 (이어 보기, F9-1).
  /// 열렸는지·왜 못 열었는지를 돌려준다 (F2-5).
  ///
  /// 영상 길이가 알려지면(= 열기가 끝나면) [start]로 정확 탐색한다.
  /// media_kit의 `Media(start:)`(mpv 시작 위치)를 먼저 써 봤지만, 가상 폰에서 `content://`
  /// 영상이 0초부터 재생돼서(2026-12-15 확인) 확실한 이 방법으로 바꿨다.
  /// 처음 한순간 0초 장면이 보일 수 있다.
  Future<OpenResult> open(String uri, {Duration start = Duration.zero}) async {
    await _ensureConfigured();
    _seekTarget.clear();
    // 엔진 오류는 mpv 기록 중 "오류" 줄에서 온다. 멀쩡한 영상에서도 해독 오류가 한 줄쯤 섞일 수 있어
    // 오류가 왔다고 바로 실패로 보지 않고, 오류 뒤 1.5초가 지나도 영상 길이를 모를 때만 실패로 본다.
    DateTime? errorAt;
    final StreamSubscription<String> errorSub = _player.stream.error.listen((
      message,
    ) {
      errorAt ??= DateTime.now();
    });
    try {
      try {
        await _player.open(Media(uri));
      } on Object {
        return OpenResult.engineError;
      }
      final DateTime giveUpAt = DateTime.now().add(openTimeout);
      while (duration <= Duration.zero) {
        final DateTime now = DateTime.now();
        final DateTime? failedAt = errorAt;
        if (failedAt != null &&
            now.difference(failedAt) > const Duration(milliseconds: 1500)) {
          return OpenResult.engineError;
        }
        if (now.isAfter(giveUpAt)) return OpenResult.timedOut;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (start > Duration.zero) {
        await seekTo(start < duration ? start : Duration.zero);
      }
      return OpenResult.opened;
    } finally {
      await errorSub.cancel();
    }
  }

  /// 이만큼 기다려도 영상 길이를 모르면 "너무 오래 걸림"으로 본다.
  static const Duration openTimeout = Duration(seconds: 15);

  Future<void> playOrPause() => _player.playOrPause();

  /// 재생 시작. 영상 끝에서 멈춘 뒤에도 다시 재생된다.
  Future<void> play() => _player.play();

  /// 재생 속도 (F8). 1·1.5·2·2.5·3배만 쓴다 (D-006, common/playback_speed.dart).
  ///
  /// media_kit 기본 설정(pitch 조절 끔)에서는 mpv의 `speed`를 바꾸고, 위에서 건
  /// `audio-pitch-correction=yes` 덕에 목소리 높이가 그대로다.
  /// 재생 화면마다 엔진을 새로 만들므로, 화면이 열릴 때 저장된 속도를 다시 건다.
  Future<void> setRate(double rate) => _player.setRate(rate);

  /// 절대 위치로 이동. media_kit은 mpv에 `seek <초> absolute`를 보내고,
  /// 위에서 건 `hr-seek=yes` 때문에 항상 정확 탐색이 된다.
  Future<void> seekTo(Duration position) => _player.seek(position);

  final SeekTarget _seekTarget = SeekTarget();

  /// 구간 반복으로 A로 돌아갈 때 (F7). 되감기·앞으로의 "마지막 목표 위치"를 버리고 이동한다 —
  /// 반복으로 위치가 바뀐 뒤 되감기를 누르면, 반복 전 목표가 아니라 A 근처에서 계산돼야 해서.
  Future<void> jumpTo(Duration position) {
    _seekTarget.clear();
    return seekTo(position);
  }

  /// 되감기·앞으로 한 번 (버튼·두 번 톡톡 공통, F4).
  ///
  /// 현재 위치가 아니라 **마지막 목표 위치**에서 [step]만큼 더한 곳으로 정확 이동한다 (D-004).
  /// 버튼과 두 번 톡톡이 반드시 이 한 곳을 거쳐야 둘을 섞어 눌러도 정확히 누적된다.
  Future<void> seekStep({required Duration step, required bool forward}) {
    final Duration target = _seekTarget.next(
      current: _player.state.position,
      duration: _player.state.duration,
      step: step,
      forward: forward,
    );
    return seekTo(target);
  }

  // ── 영상 안 자막 (MKV 등, D-005·D-012) ──────────────────────────────
  //
  // 엔진(mpv)은 자막을 화면에 그리지 않는다 — media_kit이 `sub-visibility=no`로 열고, 재생 화면은
  // `SubtitleViewConfiguration(visible: false)`로 media_kit 자막도 끈다. 엔진에게서 **지금 보일 글자**
  // (`sub-text`, media_kit `stream.subtitle`)만 받아 앱이 직접 그린다 (D-012).

  /// 영상 안 자막 트랙들. 엔진이 붙여 주는 "자동(auto)"·"끔(no)"·바깥 파일 자막은 뺀다.
  List<EmbeddedSubtitle> get embeddedSubtitles =>
      _embeddedFrom(_player.state.tracks.subtitle);

  /// 영상을 연 직후엔 트랙 목록이 조금 늦게 올 수 있어 [wait]까지 기다린다. 없으면 빈 목록.
  Future<List<EmbeddedSubtitle>> embeddedSubtitlesSoon({
    Duration wait = const Duration(seconds: 1),
  }) async {
    final List<EmbeddedSubtitle> now = embeddedSubtitles;
    if (now.isNotEmpty) return now;
    try {
      return await _player.stream.tracks
          .map((t) => _embeddedFrom(t.subtitle))
          .firstWhere((list) => list.isNotEmpty)
          .timeout(wait);
    } on TimeoutException {
      return const [];
    } on StateError {
      return const [];
    }
  }

  static List<EmbeddedSubtitle> _embeddedFrom(List<SubtitleTrack> tracks) => [
    for (final SubtitleTrack t in tracks)
      if (t.id != 'auto' && t.id != 'no' && !t.uri && !t.data)
        EmbeddedSubtitle(
          id: t.id,
          title: t.title,
          language: t.language,
          isDefault: t.isDefault ?? false,
        ),
  ];

  /// 영상 안 자막 트랙 고르기. null이면 끔 — 자막 파일을 쓸 때는 엔진이 자막을 해독하지 않게 끈다.
  Future<void> selectEmbedded(String? id) => _player.setSubtitleTrack(
    id == null ? SubtitleTrack.no() : SubtitleTrack(id, null, null),
  );

  /// 영상 안 자막의 싱크 (F6). 파일 자막은 앱이 문장을 찾을 때 싱크를 적용하지만(D-012),
  /// 영상 안 자막은 엔진이 지금 글자만 주므로 엔진의 `sub-delay`로 맞춘다. + = 자막 늦게 (같은 방향).
  Future<void> setSubtitleDelay(Duration delay) async {
    final platform = _player.platform;
    if (platform is NativePlayer) {
      await platform.setProperty(
        'sub-delay',
        (delay.inMilliseconds / 1000).toStringAsFixed(3),
      );
      // 멈춘 상태에서는 엔진이 자막을 다시 고르지 않아, 싱크를 앞당겨도 글자가 안 바뀐다
      // (가상 폰에서 확인, 2026-12-15). 같은 자리로 정확 탐색해 다시 고르게 한다 — 위치는 그대로.
      if (!_player.state.playing) await seekTo(_player.state.position);
    }
  }

  /// 영상 안 자막의 지금 글자 (없으면 빈 글자).
  Stream<String> get embeddedTextStream =>
      _player.stream.subtitle.map(_firstLine);
  String get embeddedText => _firstLine(_player.state.subtitle);

  static String _firstLine(List<String> lines) =>
      lines.isEmpty ? '' : lines.first.trim();
  Stream<Duration> get positionStream => _player.stream.position;
  Stream<Duration> get durationStream => _player.stream.duration;
  Stream<bool> get playingStream => _player.stream.playing;

  Duration get position => _player.state.position;
  Duration get duration => _player.state.duration;
  bool get isPlaying => _player.state.playing;

  Future<void> dispose() async {
    await _positionSub.cancel();
    await _player.dispose();
  }
}

/// 영상을 연 결과 (F2-5). 실패 이유를 쉬운 말로 바꾸는 건 `open_failure.dart`.
enum OpenResult {
  /// 열려서 재생 중.
  opened,

  /// 재생 엔진이 못 읽음 — 지원하지 않는 형식, 망가진 파일, 또는 파일을 읽을 수 없음.
  engineError,

  /// [PlayerService.openTimeout] 동안 열리지도 실패하지도 않음.
  timedOut,
}
