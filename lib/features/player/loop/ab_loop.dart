/// 구간 반복 A-B 규칙 (F7, D-007·D-011·D-013·D-014).
///
/// 순수 Dart — 지정·미세 조정·검사·"B에 닿으면 A로"·횟수 세기를 `dart test`로 시험하려고
/// 화면·엔진과 떼어 놓았다 (D-016). 값은 바꾸지 않고(불변) 새 값을 돌려준다 — 자막 설정과 같은 방식.
library;

/// 반복 횟수 (D-014). 처음 값은 무한.
enum LoopCount {
  three(3, '3회'),
  five(5, '5회'),
  ten(10, '10회'),
  infinite(null, '무한');

  const LoopCount(this.times, this.label);

  /// 들을 횟수. 무한이면 null.
  final int? times;
  final String label;

  static LoopCount byName(Object? name) {
    for (final LoopCount c in values) {
      if (c.name == name) return c;
    }
    return infinite;
  }
}

/// A·B를 정할 수 없을 때의 이유. 화면이 그대로 알려 준다 (F7-5).
class LoopError {
  const LoopError(this.message);
  final String message;

  static const LoopError bBeforeA = LoopError('끝이 시작보다 앞입니다');
  static const LoopError noA = LoopError('시작(A)을 먼저 정해 주세요');
}

/// 위치 알림 한 번에 대한 판단 결과.
sealed class LoopStep {
  const LoopStep();
}

/// 할 일 없음.
class LoopNothing extends LoopStep {
  const LoopNothing();
}

/// A로 돌아가 다시 듣는다. [loop]는 횟수를 센 다음 값.
class LoopJumpToA extends LoopStep {
  const LoopJumpToA(this.loop);
  final AbLoop loop;
}

/// 정한 횟수를 다 들었다 — 반복을 끄고 B 뒤로 이어서 재생 (D-014). [loop]는 꺼진 값.
class LoopFinished extends LoopStep {
  const LoopFinished(this.loop);
  final AbLoop loop;
}

class AbLoop {
  const AbLoop({
    this.a,
    this.b,
    this.enabled = false,
    this.count = LoopCount.infinite,
    this.heard = 1,
  });

  /// 시작점·끝점. 안 정했으면 null. 늘 `a < b` (둘 다 있을 때).
  final Duration? a;
  final Duration? b;

  /// 반복 중인지. A·B 값은 꺼도 남는다 (F7-7).
  final bool enabled;
  final LoopCount count;

  /// 지금 몇 번째 듣는 중인지 (1부터). 판의 "2 / 5회" 표시.
  final int heard;

  /// 구간이 가장 짧아도 이만큼은 돼야 한다. 0.1초짜리 구간은 반복이 아니라 떨림이 된다.
  static const Duration minLength = Duration(milliseconds: 300);

  /// 위치 알림 두 번 사이에 이보다 많이 움직였으면 "재생"이 아니라 "이동"으로 본다.
  /// 위치 알림은 보통 0.1초 안쪽으로 오고, 3배 속도에서도 1초를 넘지 않는다.
  static const Duration playbackJumpLimit = Duration(seconds: 1);

  bool get hasA => a != null;
  bool get isComplete => a != null && b != null;

  /// [A-B] 버튼 다음 누름이 무엇을 하는지 — 버튼 글자와 시험에 쓴다.
  /// 없음 → A 정하기, A만 → B 정하기, 둘 다 → 지우기 (D-013).
  QuickAction get nextQuickAction => a == null
      ? QuickAction.setA
      : (b == null ? QuickAction.setB : QuickAction.clear);

  AbLoop _copy({
    Duration? a,
    Duration? b,
    bool? enabled,
    LoopCount? count,
    int? heard,
    bool clearB = false,
  }) => AbLoop(
    a: a ?? this.a,
    b: clearB ? null : (b ?? this.b),
    enabled: enabled ?? this.enabled,
    count: count ?? this.count,
    heard: heard ?? this.heard,
  );

  /// 처음 상태(A·B 없음, 꺼짐). 반복 횟수는 남긴다 — 사람이 고른 습관이라서.
  AbLoop cleared() => AbLoop(count: count);

  /// 반복을 켠다 — 첫 번째 듣기부터 센다. A·B가 다 있어야 켜진다.
  AbLoop started() => isComplete ? _copy(enabled: true, heard: 1) : this;

  AbLoop stopped() => _copy(enabled: false, heard: 1);

  AbLoop withCount(LoopCount c) => _copy(count: c, heard: 1);

  /// A 정하기. B보다 뒤(또는 너무 가까움)면 오류. [duration]을 알면 그 안으로 맞춘다.
  Object withA(Duration value, {Duration? duration}) {
    final Duration v = _clamp(value, duration);
    final Duration? end = b;
    if (end != null && end - v < minLength) return LoopError.bBeforeA;
    return _copy(a: v);
  }

  /// B 정하기. A가 없거나 A보다 앞(또는 너무 가까움)이면 오류.
  Object withB(Duration value, {Duration? duration}) {
    final Duration? start = a;
    if (start == null) return LoopError.noA;
    final Duration v = _clamp(value, duration);
    if (v - start < minLength) return LoopError.bBeforeA;
    return _copy(b: v);
  }

  /// [A-B] 버튼 한 번 (D-013). 돌려주는 값: 새 [AbLoop] 또는 [LoopError].
  /// B를 정하면 **바로 반복 시작** (F7-2) — 화면은 A로 이동시킨다.
  Object quickPress(Duration position, {Duration? duration}) {
    switch (nextQuickAction) {
      case QuickAction.setA:
        // A만 있는 상태에서 B를 새로 받으려고 B는 비운다.
        final Duration v = _clamp(position, duration);
        return AbLoop(a: v, count: count);
      case QuickAction.setB:
        final Object next = withB(position, duration: duration);
        return next is AbLoop ? next.started() : next;
      case QuickAction.clear:
        return cleared();
    }
  }

  /// 재생 위치가 들어올 때마다 (F7-6·F7-11).
  ///
  /// **B를 재생으로 지나갈 때만** A로 돌아간다: 직전 위치가 B 앞이고 지금 위치가 B 이상이며,
  /// 그 사이 움직임이 [playbackJumpLimit]보다 작을 때. 그래서
  /// - 반복 중 구간 밖(앞)으로 되감아도 반복은 켜진 채, 다시 B에 닿으면 A로 (D-011).
  /// - 앞으로 버튼으로 B를 훌쩍 넘으면 "이동"이라 끌려오지 않는다 — 사람이 일부러 넘긴 것.
  LoopStep onPosition({required Duration previous, required Duration current}) {
    final Duration? start = a;
    final Duration? end = b;
    if (!enabled || start == null || end == null) return const LoopNothing();
    final bool crossed = previous < end && current >= end;
    final bool byPlayback = current - previous < playbackJumpLimit;
    if (!crossed || !byPlayback) return const LoopNothing();
    final int? times = count.times;
    if (times != null && heard >= times) {
      return LoopFinished(stopped());
    }
    return LoopJumpToA(_copy(heard: heard + 1));
  }

  /// 판·버튼에 보일 횟수: `2 / 5회`, 무한이면 `2회째`.
  String get progressLabel {
    final int? times = count.times;
    return times == null ? '$heard회째' : '$heard / $times회';
  }

  static Duration _clamp(Duration v, Duration? duration) {
    if (v.isNegative) return Duration.zero;
    if (duration != null && duration > Duration.zero && v > duration) {
      return duration;
    }
    // 0.1초 단위로 — 화면 표시(0.1초)와 저장 값이 어긋나지 않게.
    return Duration(milliseconds: (v.inMilliseconds ~/ 100) * 100);
  }

  /// 영상마다 저장 (F7-10). 반복 중이었는지도 남긴다 — 다시 열면 그 문장을 계속 듣게.
  Map<String, Object?> toJson() => {
    if (a != null) 'aMs': a!.inMilliseconds,
    if (b != null) 'bMs': b!.inMilliseconds,
    'enabled': enabled,
    'count': count.name,
  };

  /// 망가진 값은 받아 준다: A·B가 이상하면 버리고, 반복은 A·B가 다 있을 때만 켠다.
  factory AbLoop.fromJson(Object? json) {
    if (json is! Map) return const AbLoop();
    final Object? aMs = json['aMs'];
    final Object? bMs = json['bMs'];
    final Duration? a = aMs is int && aMs >= 0
        ? Duration(milliseconds: aMs)
        : null;
    Duration? b = bMs is int && bMs >= 0 ? Duration(milliseconds: bMs) : null;
    if (a == null || (b != null && b - a < minLength)) b = null;
    final Object? enabled = json['enabled'];
    return AbLoop(
      a: a,
      b: b,
      enabled: enabled == true && a != null && b != null,
      count: LoopCount.byName(json['count']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AbLoop &&
      other.a == a &&
      other.b == b &&
      other.enabled == enabled &&
      other.count == count &&
      other.heard == heard;

  @override
  int get hashCode => Object.hash(a, b, enabled, count, heard);
}

enum QuickAction { setA, setB, clear }
