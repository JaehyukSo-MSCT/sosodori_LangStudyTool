/// 최근 본 영상 목록과 이어 보기 위치 (F2-3·F2-4·F9-1·F9-5).
///
/// 순수 Dart — 목록 규칙(맨 앞으로 올리기·최대 개수·지우기·이어 볼 위치)을 `dart test`로
/// 시험하려고 저장소(shared_preferences)와 떼어 놓았다 (D-016). 저장은 settings_store.dart.
///
/// 마지막 위치를 [VideoPrefs](영상마다 자막 값)가 아니라 여기 둔 이유: 위치는 재생 중
/// 몇 초마다 바뀌고, 홈 화면 카드도 위치·전체 길이·본 날짜를 같이 보여 줘야 해서
/// 목록 한 줄에 함께 두는 편이 단순하다.
library;

class RecentVideo {
  const RecentVideo({
    required this.uri,
    required this.name,
    required this.openedAt,
    this.position = Duration.zero,
    this.duration = Duration.zero,
  });

  /// 영상 주소 (`content://…`). 영상마다 저장한 값([VideoPrefs])의 이름표와 같다.
  final String uri;

  /// 카드에 보일 파일 이름.
  final String name;

  /// 마지막으로 본 날짜·시각 — 목록 순서와 카드의 "12월 8일".
  final DateTime openedAt;

  /// 마지막 위치. 다시 열면 여기부터 (F9-1).
  final Duration position;

  /// 전체 길이. 모르면 0 — 카드의 본 비율 막대와 "끝까지 봤는지" 판단에 쓴다.
  final Duration duration;

  /// 끝에서 이만큼 안쪽까지 봤으면 "다 본 것"으로 보고 다음엔 처음부터 튼다.
  /// 끝 1초 앞에서 다시 열려 바로 끝나 버리는 일을 막으려고.
  static const Duration finishedMargin = Duration(seconds: 5);

  /// 다시 열 때 시작할 위치. 다 봤으면(끝 5초 안) 처음부터.
  Duration get resumePosition {
    if (position <= Duration.zero) return Duration.zero;
    if (duration > Duration.zero && position >= duration - finishedMargin) {
      return Duration.zero;
    }
    return position;
  }

  /// 본 비율 0.0~1.0. 길이를 모르면 0.
  double get progress {
    if (duration <= Duration.zero) return 0;
    return (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
  }

  RecentVideo copyWith({
    String? name,
    DateTime? openedAt,
    Duration? position,
    Duration? duration,
  }) => RecentVideo(
    uri: uri,
    name: name ?? this.name,
    openedAt: openedAt ?? this.openedAt,
    position: position ?? this.position,
    duration: duration ?? this.duration,
  );

  Map<String, Object?> toJson() => {
    'uri': uri,
    'name': name,
    'openedAt': openedAt.millisecondsSinceEpoch,
    'positionMs': position.inMilliseconds,
    'durationMs': duration.inMilliseconds,
  };

  /// 망가진 줄은 null — 목록에서 그 줄만 빠지고 앱은 죽지 않는다.
  static RecentVideo? fromJson(Object? json) {
    if (json is! Map) return null;
    final Object? uri = json['uri'];
    final Object? name = json['name'];
    final Object? openedAt = json['openedAt'];
    if (uri is! String || uri.isEmpty) return null;
    final Object? pos = json['positionMs'];
    final Object? dur = json['durationMs'];
    return RecentVideo(
      uri: uri,
      name: name is String && name.isNotEmpty ? name : uri,
      openedAt: DateTime.fromMillisecondsSinceEpoch(
        openedAt is int ? openedAt : 0,
      ),
      position: Duration(milliseconds: pos is int && pos > 0 ? pos : 0),
      duration: Duration(milliseconds: dur is int && dur > 0 ? dur : 0),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RecentVideo &&
      other.uri == uri &&
      other.name == name &&
      other.openedAt == openedAt &&
      other.position == position &&
      other.duration == duration;

  @override
  int get hashCode => Object.hash(uri, name, openedAt, position, duration);
}

/// 목록 규칙. 목록은 늘 "최근에 연 것이 맨 앞" 순서다.
class RecentVideos {
  const RecentVideos._();

  /// 목록에 남길 최대 개수. 넘치면 가장 오래된 것부터 빠진다 (파일은 그대로).
  static const int maxCount = 50;

  /// 영상을 열 때: 맨 앞으로 올린다. 전에 본 영상이면 마지막 위치·길이는 그대로 둔다.
  static List<RecentVideo> opened(
    List<RecentVideo> list, {
    required String uri,
    required String name,
    required DateTime now,
  }) {
    final RecentVideo? old = find(list, uri);
    final RecentVideo entry =
        old?.copyWith(name: name, openedAt: now) ??
        RecentVideo(uri: uri, name: name, openedAt: now);
    return [entry, ...list.where((v) => v.uri != uri)].take(maxCount).toList();
  }

  /// 재생 중 위치 저장. 목록에 없는 영상이면 그대로 둔다 (열 때 [opened]가 먼저 넣는다).
  static List<RecentVideo> withPosition(
    List<RecentVideo> list, {
    required String uri,
    required Duration position,
    required Duration duration,
  }) => [
    for (final RecentVideo v in list)
      if (v.uri == uri)
        v.copyWith(
          position: position.isNegative ? Duration.zero : position,
          // 길이를 아직 모르면(0) 전에 알던 길이를 지우지 않는다.
          duration: duration > Duration.zero ? duration : v.duration,
        )
      else
        v,
  ];

  /// 목록에서 지우기 (F2-4). 폰의 영상 파일은 건드리지 않는다.
  static List<RecentVideo> removed(List<RecentVideo> list, String uri) =>
      list.where((v) => v.uri != uri).toList();

  static RecentVideo? find(List<RecentVideo> list, String uri) {
    for (final RecentVideo v in list) {
      if (v.uri == uri) return v;
    }
    return null;
  }

  static List<Object?> toJson(List<RecentVideo> list) => [
    for (final RecentVideo v in list) v.toJson(),
  ];

  /// 망가진 줄은 빼고, 같은 영상이 두 번 있으면 앞의 것만 남긴다.
  static List<RecentVideo> fromJson(Object? json) {
    if (json is! List) return const [];
    final List<RecentVideo> out = [];
    for (final Object? item in json) {
      final RecentVideo? v = RecentVideo.fromJson(item);
      if (v != null && find(out, v.uri) == null) out.add(v);
    }
    return out.take(maxCount).toList();
  }
}
