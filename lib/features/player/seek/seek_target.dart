/// 되감기·앞으로의 "목표 위치 누적" 계산 (F4-3·F4-4·F4-6, D-004).
///
/// 왜 따로 두나: 정확 이동은 이 앱의 핵심 약속이라, 화면·엔진과 떼어서
/// PC에서 자동 시험(`test/seek_target_test.dart`)으로 꼼꼼히 확인하려고.
///
/// 핵심 규칙: 연속으로 누르면 **"현재 재생 위치"가 아니라 "마지막 목표 위치"**에서 더한다.
/// 이동은 즉시 끝나지 않아서, 이동 중에 또 누르면 재생 위치가 아직 옛 값이다.
/// 그 옛 값에 더하면 누른 횟수만큼 움직이지 않는다 (예: 1초 되감기 3번 → 2초만 이동).
class SeekTarget {
  SeekTarget({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  Duration? _target;
  DateTime? _setAt;

  /// 이동 목표에 "도착했다"고 보는 범위: 목표 ~ 목표+0.3초.
  ///
  /// 왜 위쪽으로만: 앞으로 이동 중에는 아직 옛 위치(목표보다 앞)가 들어오고,
  /// 되감기 중에는 옛 위치가 목표보다 간격(최소 1초) 이상 뒤에 있다.
  /// 그래서 "목표 이상, 0.3초 이내"인 위치는 이동이 끝난 뒤의 위치뿐이다.
  static const Duration arriveWindow = Duration(milliseconds: 300);

  /// 이 시간이 지나도 도착 소식이 없으면 목표를 버린다 (이동 실패·멈춤 대비).
  /// 사람이 "연속으로" 누르는 간격보다 충분히 길게.
  static const Duration staleAfter = Duration(seconds: 3);

  /// 끝에서 멈출 때 끝보다 이만큼 앞에 선다 (F4-6).
  /// 정확히 끝으로 가면 재생이 끝나 버려 화면이 사라질 수 있어서.
  static const Duration endMargin = Duration(milliseconds: 100);

  /// 지금 들고 있는 목표 (시험·화면 표시용). 없으면 null.
  Duration? get pending => _activeTarget();

  /// 버튼(또는 두 번 톡톡) 한 번에 갈 위치를 계산하고 목표로 기억한다.
  ///
  /// [current] 지금 재생 위치, [duration] 영상 길이(모르면 0),
  /// [step] 이동 간격, [forward] true = 앞으로, false = 되감기.
  Duration next({
    required Duration current,
    required Duration duration,
    required Duration step,
    required bool forward,
  }) {
    final Duration base = _activeTarget() ?? current;
    Duration target = forward ? base + step : base - step;

    if (target < Duration.zero) target = Duration.zero;
    if (duration > Duration.zero) {
      Duration last = duration - endMargin;
      if (last < Duration.zero) last = Duration.zero;
      if (target > last) target = last;
    }

    _target = target;
    _setAt = _clock();
    return target;
  }

  /// 재생 위치가 새로 들어올 때마다 부른다. 목표에 도착했으면 목표를 비운다.
  void onPosition(Duration position) {
    final Duration? target = _activeTarget();
    if (target == null) return;
    if (position >= target && position - target <= arriveWindow) {
      clear();
    }
  }

  /// 영상을 새로 열 때 등, 목표를 버린다.
  void clear() {
    _target = null;
    _setAt = null;
  }

  Duration? _activeTarget() {
    final Duration? target = _target;
    final DateTime? setAt = _setAt;
    if (target == null || setAt == null) return null;
    if (_clock().difference(setAt) > staleAfter) {
      clear();
      return null;
    }
    return target;
  }
}
