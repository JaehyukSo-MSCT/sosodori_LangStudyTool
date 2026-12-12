/// 자막 설정: 켜짐/꺼짐 · 언어 · 글자 크기 · 싱크 (F5-1·F5-7·F5-8·F6).
///
/// Flutter 화면 부품을 쓰지 않는 순수 Dart — 규칙(싱크 0.1초 단위, 직접 입력 읽기 등)을
/// `dart test`로 시험하려고 화면과 떼어 놓았다 (D-016).
/// 값은 바꿀 때마다 새 묶음을 만든다(불변) — 화면이 "무엇이 바뀌었는지" 헷갈리지 않게.
///
/// TODO(F9): 영상마다(싱크·언어)·앱 전체(글자 크기) 저장. 저장 방법은 F9에서 정한다.
library;

import 'subtitle_track.dart';

/// 자막 글자 크기 4단계 (F5-8, UIUX 8장: 작게·보통·크게·아주 크게).
///
/// 숫자는 세로 화면 폰 기준 글자 크기(논리 픽셀). 공부용이라 일반 재생기보다 한 단계 크게 잡았다.
enum SubtitleSize {
  small('작게', 16),
  normal('보통', 20),
  large('크게', 26),
  extraLarge('아주 크게', 32);

  const SubtitleSize(this.label, this.fontSize);

  final String label;
  final double fontSize;
}

class SubtitleSettings {
  const SubtitleSettings({
    this.enabled = true,
    this.tracks = const [],
    this.trackIndex = 0,
    this.size = SubtitleSize.normal,
    this.offset = Duration.zero,
  });

  /// 자막 켜짐 (F5-1). 기본은 켜짐 — 자막을 보려고 여는 앱이라서.
  final bool enabled;

  /// 고를 수 있는 언어들 (SMI 안 여러 언어 등, F5-7).
  final List<SubtitleTrack> tracks;
  final int trackIndex;

  final SubtitleSize size;

  /// 자막 싱크 (F6, D-012). + = 자막 늦게, − = 자막 일찍. 늘 0.1초 단위.
  final Duration offset;

  /// 싱크 한계: ±10분. 이보다 크면 잘못 누른 것이라 보고 막는다.
  static const Duration maxOffset = Duration(minutes: 10);

  /// 지금 보여 줄 문장 목록. 자막이 없으면 null.
  SubtitleTrack? get track =>
      tracks.isEmpty ? null : tracks[trackIndex.clamp(0, tracks.length - 1)];

  /// 언어가 둘 이상일 때만 언어 고르기를 보인다 (SCREENS S2-a "하나뿐이면 숨김").
  bool get hasLanguageChoice => tracks.length > 1;

  SubtitleSettings toggled() => _copy(enabled: !enabled);

  SubtitleSettings withEnabled(bool value) => _copy(enabled: value);

  SubtitleSettings withTracks(List<SubtitleTrack> value) =>
      _copy(tracks: List.unmodifiable(value), trackIndex: 0);

  SubtitleSettings withTrackIndex(int value) =>
      _copy(trackIndex: value.clamp(0, tracks.isEmpty ? 0 : tracks.length - 1));

  SubtitleSettings withSize(SubtitleSize value) => _copy(size: value);

  /// 싱크를 [delta]만큼 (버튼 −1·−0.1·+0.1·+1, F6-1).
  SubtitleSettings nudged(Duration delta) => withOffset(offset + delta);

  /// 싱크를 정확히 [value]로 (직접 입력·0으로, F6-2·F6-3). 0.1초 단위로 맞추고 ±10분으로 막는다.
  SubtitleSettings withOffset(Duration value) {
    // 0.1초 단위로 반올림 — −0.1을 여러 번 눌러도 0.30000001초 같은 찌꺼기가 안 남게.
    final int tenths = (value.inMicroseconds / 100000).round();
    final int maxTenths = maxOffset.inMilliseconds ~/ 100;
    final int clamped = tenths.clamp(-maxTenths, maxTenths);
    return _copy(offset: Duration(milliseconds: clamped * 100));
  }

  SubtitleSettings _copy({
    bool? enabled,
    List<SubtitleTrack>? tracks,
    int? trackIndex,
    SubtitleSize? size,
    Duration? offset,
  }) {
    return SubtitleSettings(
      enabled: enabled ?? this.enabled,
      tracks: tracks ?? this.tracks,
      trackIndex: trackIndex ?? this.trackIndex,
      size: size ?? this.size,
      offset: offset ?? this.offset,
    );
  }
}

/// 싱크 값을 글자로: `+1.2초`, `−0.5초`, `0.0초` (F6-4, UIUX 4장 `자막 +1.2초`).
/// 빼기는 버튼([−1])과 같은 긴 빼기표(−)를 쓴다.
String formatSubtitleOffset(Duration offset) {
  final int tenths = (offset.inMilliseconds / 100).round();
  if (tenths == 0) return '0.0초';
  final String sign = tenths > 0 ? '+' : '−';
  final int a = tenths.abs();
  return '$sign${a ~/ 10}.${a % 10}초';
}

/// 직접 입력한 싱크 글자 → 값 (F6-2). 못 읽으면 null.
///
/// 받는 것: `-2.3`, `+1`, `1.5`, `2,5`(쉼표 소수점), `−0.4`(긴 빼기표), 앞뒤 띄어쓰기, 끝의 `초`.
Duration? parseSubtitleOffset(String input) {
  final String s = input
      .trim()
      .replaceAll('−', '-')
      .replaceAll(',', '.')
      .replaceAll(RegExp(r'\s*초$'), '')
      .replaceAll(' ', '');
  if (!RegExp(r'^[+-]?(\d+(\.\d*)?|\.\d+)$').hasMatch(s)) return null;
  final double? seconds = double.tryParse(s);
  if (seconds == null) return null;
  return Duration(milliseconds: (seconds * 1000).round());
}
