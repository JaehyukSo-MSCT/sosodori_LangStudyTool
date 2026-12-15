import 'dart:async';

/// 재생 화면 조작 버튼 보이기/숨기기 규칙 (F3-6, UIUX 5장).
///
/// - 영상 한 번 누르기 = 보이기/숨기기.
/// - **재생 중**이고, 붙잡는 것(판·진행 막대 끌기)이 없으면 [hideAfter](3초) 뒤 저절로 숨김.
/// - 일시정지되면 다시 보인다 — 멈춘 화면에서 버튼을 찾아 헤매지 않게.
/// - 화면을 만질 때마다 숨김 시계를 처음부터.
///
/// "손가락이 닿아 있는 동안"을 손가락 수로 세지 않는다 — 시스템 창(전체 화면 안내 등)이
/// 손가락 떼기를 가로채면 수가 틀어져 버튼이 영영 안 숨겨져서(가상 폰에서 확인, 2026-12-15).
/// 대신 오래 붙잡는 동작(판 열기, 막대 끌기)만 [hold]/[release]로 알린다.
///
/// 화면 부품과 떨어진 순수 Dart라 자동 시험을 할 수 있다. 바뀌면 [onChanged]를 부른다.
class ControlsVisibility {
  ControlsVisibility({
    required this.onChanged,
    this.hideAfter = const Duration(seconds: 3),
  });

  final void Function() onChanged;
  final Duration hideAfter;

  bool _visible = true;
  bool _playing = false;
  int _holds = 0;
  Timer? _timer;

  bool get visible => _visible;

  /// 영상 칸 한 번 누르기.
  void tap() => _set(!_visible);

  /// 숨겨진 버튼 자리를 눌렀을 때 — 버튼만 보이고 누르지는 않는다 (D-013).
  void show() => _set(true);

  /// 화면을 만짐 — 보이는 중이면 3초를 처음부터 다시 센다.
  void touched() => _restart();

  void setPlaying(bool playing) {
    if (_playing == playing) return;
    _playing = playing;
    if (!playing && !_visible) {
      _set(true);
      return;
    }
    _restart();
  }

  /// 판(자막·구간 반복·속도·간격)이 열림, 진행 막대를 끌기 시작함 — 끝날 때까지 숨기지 않는다.
  void hold() {
    _holds++;
    _restart();
  }

  /// [hold]가 끝남. 거기서부터 3초.
  void release() {
    if (_holds > 0) _holds--;
    _restart();
  }

  void dispose() => _timer?.cancel();

  void _set(bool visible) {
    if (_visible != visible) {
      _visible = visible;
      onChanged();
    }
    _restart();
  }

  void _restart() {
    _timer?.cancel();
    _timer = null;
    if (_visible && _playing && _holds == 0) {
      _timer = Timer(hideAfter, () => _set(false));
    }
  }
}
