/// 껐다 켜도 남는 값들 (F9, D-019).
///
/// 두 묶음으로 나눈다 (FEATURES F9-2·F9-3):
/// - [AppPrefs] **앱 전체**: 이동 간격 · 자막 글자 크기 · 재생 속도 · 진동 · 자막 인코딩. 어떤 영상을 열어도 같다.
/// - [VideoPrefs] **영상마다**: 자막 켜짐 · 언어 · 싱크 · 고른 자막 파일(또는 영상 안 자막) · 구간 반복.
///   처음 여는 영상은 처음값으로 시작하고, 전에 본 영상을 다시 열면 그 영상의 값이 돌아온다
///   (대표 결정 2026-12-14).
///
/// 순수 Dart — 저장 형식(JSON) 읽기·쓰기를 `dart test`로 시험하려고 저장소(shared_preferences)와
/// 떼어 놓았다 (D-016). 읽을 때는 **망가진 값도 받아 준다**: 앱을 고치다 형식이 바뀌어도
/// 앱이 죽지 않고 그 칸만 처음값으로 돌아간다.
library;

import '../features/player/subtitles/subtitle_decoder.dart';
import '../features/player/subtitles/subtitle_settings.dart';
import '../features/player/loop/ab_loop.dart';
import 'playback_speed.dart';

class AppPrefs {
  const AppPrefs({
    this.stepSeconds = 1,
    this.subtitleSize = SubtitleSize.normal,
    this.speed = 1.0,
    this.haptics = true,
    this.subtitleEncoding = SubtitleEncoding.auto,
  });

  /// 되감기·앞으로 간격 1~10초 (F4, D-011).
  final int stepSeconds;
  final SubtitleSize subtitleSize;

  /// 재생 속도 — 앱 전체에 하나, 마지막 속도를 기억한다 (F8-4, D-013).
  final double speed;

  /// 버튼을 누를 때 아주 짧은 진동 (UIUX 2장, D-013). 설정 화면에서 끌 수 있다.
  final bool haptics;

  /// 자막 글자 인코딩 — 자동 판별이 틀려 글자가 깨질 때만 바꾼다 (설정 화면 S3).
  final SubtitleEncoding subtitleEncoding;

  AppPrefs copyWith({
    int? stepSeconds,
    SubtitleSize? subtitleSize,
    double? speed,
    bool? haptics,
    SubtitleEncoding? subtitleEncoding,
  }) => AppPrefs(
    stepSeconds: stepSeconds ?? this.stepSeconds,
    subtitleSize: subtitleSize ?? this.subtitleSize,
    speed: speed ?? this.speed,
    haptics: haptics ?? this.haptics,
    subtitleEncoding: subtitleEncoding ?? this.subtitleEncoding,
  );

  Map<String, Object?> toJson() => {
    'stepSeconds': stepSeconds,
    'subtitleSize': subtitleSize.name,
    'speed': speed,
    'haptics': haptics,
    'subtitleEncoding': subtitleEncoding.name,
  };

  factory AppPrefs.fromJson(Object? json) {
    if (json is! Map) return const AppPrefs();
    final Object? step = json['stepSeconds'];
    final Object? haptics = json['haptics'];
    return AppPrefs(
      stepSeconds: step is int ? step.clamp(1, 10) : 1,
      subtitleSize: _sizeByName(json['subtitleSize']),
      speed: speedFromJson(json['speed']),
      haptics: haptics is bool ? haptics : true,
      subtitleEncoding: _encodingByName(json['subtitleEncoding']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppPrefs &&
      other.stepSeconds == stepSeconds &&
      other.subtitleSize == subtitleSize &&
      other.speed == speed &&
      other.haptics == haptics &&
      other.subtitleEncoding == subtitleEncoding;

  @override
  int get hashCode =>
      Object.hash(stepSeconds, subtitleSize, speed, haptics, subtitleEncoding);
}

class VideoPrefs {
  const VideoPrefs({
    this.subtitlesEnabled = true,
    this.trackIndex = 0,
    this.offset = Duration.zero,
    this.subtitleUri,
    this.subtitleName,
    this.embeddedTrackId,
    this.loop = const AbLoop(),
  });

  final bool subtitlesEnabled;

  /// 자막 안 여러 언어 중 몇 번째 (SMI 한국어/English 등).
  final int trackIndex;

  /// 자막 싱크. + = 자막 늦게.
  final Duration offset;

  /// 이 영상에 고른 자막 파일 주소·이름. 안 골랐으면 null.
  final String? subtitleUri;
  final String? subtitleName;

  /// 영상 안 자막(MKV 등)을 쓰면 그 트랙 번호 (엔진 `sid`). 자막 파일을 고르면 null — 둘 중 하나만.
  final String? embeddedTrackId;

  /// 구간 반복 A·B·켜짐·횟수 (F7-10). 몇 번째 듣는 중인지는 남기지 않는다.
  final AbLoop loop;

  VideoPrefs copyWith({
    bool? subtitlesEnabled,
    int? trackIndex,
    Duration? offset,
    String? subtitleUri,
    String? subtitleName,
    String? embeddedTrackId,
    AbLoop? loop,
  }) => VideoPrefs(
    subtitlesEnabled: subtitlesEnabled ?? this.subtitlesEnabled,
    trackIndex: trackIndex ?? this.trackIndex,
    offset: offset ?? this.offset,
    subtitleUri: subtitleUri ?? this.subtitleUri,
    subtitleName: subtitleName ?? this.subtitleName,
    embeddedTrackId: embeddedTrackId ?? this.embeddedTrackId,
    loop: loop ?? this.loop,
  );

  Map<String, Object?> toJson() => {
    'subtitlesEnabled': subtitlesEnabled,
    'trackIndex': trackIndex,
    'offsetMs': offset.inMilliseconds,
    if (subtitleUri != null) 'subtitleUri': subtitleUri,
    if (subtitleName != null) 'subtitleName': subtitleName,
    if (embeddedTrackId != null) 'embeddedTrackId': embeddedTrackId,
    'loop': loop.toJson(),
  };

  factory VideoPrefs.fromJson(Object? json) {
    if (json is! Map) return const VideoPrefs();
    final Object? enabled = json['subtitlesEnabled'];
    final Object? track = json['trackIndex'];
    final Object? offsetMs = json['offsetMs'];
    final Object? uri = json['subtitleUri'];
    final Object? name = json['subtitleName'];
    final Object? embedded = json['embeddedTrackId'];
    // 싱크는 화면과 같은 규칙(0.1초 단위·±10분)으로 다시 맞춘다.
    final Duration offset = const SubtitleSettings()
        .withOffset(Duration(milliseconds: offsetMs is int ? offsetMs : 0))
        .offset;
    return VideoPrefs(
      subtitlesEnabled: enabled is bool ? enabled : true,
      trackIndex: track is int && track >= 0 ? track : 0,
      offset: offset,
      subtitleUri: uri is String ? uri : null,
      subtitleName: name is String ? name : null,
      embeddedTrackId: embedded is String ? embedded : null,
      loop: AbLoop.fromJson(json['loop']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is VideoPrefs &&
      other.subtitlesEnabled == subtitlesEnabled &&
      other.trackIndex == trackIndex &&
      other.offset == offset &&
      other.subtitleUri == subtitleUri &&
      other.subtitleName == subtitleName &&
      other.embeddedTrackId == embeddedTrackId &&
      other.loop == loop;

  @override
  int get hashCode => Object.hash(
    subtitlesEnabled,
    trackIndex,
    offset,
    subtitleUri,
    subtitleName,
    embeddedTrackId,
    loop,
  );
}

SubtitleSize _sizeByName(Object? name) {
  for (final SubtitleSize s in SubtitleSize.values) {
    if (s.name == name) return s;
  }
  return SubtitleSize.normal;
}

SubtitleEncoding _encodingByName(Object? name) {
  for (final SubtitleEncoding e in SubtitleEncoding.values) {
    if (e.name == name) return e;
  }
  return SubtitleEncoding.auto;
}
