// 정확 이동 "목표 위치 누적" 자동 시험 (F4-3·F4-4·F4-6, D-004).
// 폰 없이 PC에서 `dart test`로 돌린다. 실제 영상에서의 정확도는 TEST_CHECKLIST로 폰에서 확인.

// flutter_test 대신 package:test — Windows 스마트 앱 컨트롤이 flutter_tester.exe를 막아서
// `dart test`로 돌린다 (D-016). 그래서 이 시험들은 Flutter 화면 부품을 쓰지 않는 순수 Dart여야 한다.
import 'package:test/test.dart';

import 'package:langstudytool/features/player/seek/seek_target.dart';

Duration s(num seconds) => Duration(milliseconds: (seconds * 1000).round());

void main() {
  late DateTime now;
  late SeekTarget seek;

  setUp(() {
    now = DateTime(2026, 12, 11, 12);
    seek = SeekTarget(clock: () => now);
  });

  Duration press({
    required Duration current,
    bool forward = false,
    num step = 1,
    num duration = 600,
  }) => seek.next(
    current: current,
    duration: s(duration),
    step: s(step),
    forward: forward,
  );

  test('1번 누르면 정확히 간격만큼 (F4-3)', () {
    expect(press(current: s(10)), s(9));
    seek.onPosition(s(9));
    expect(press(current: s(9), forward: true, step: 7), s(16));
  });

  test('이동 중에 빠르게 5번 → 현재 위치가 안 바뀌어도 5초 전 (F4-4)', () {
    // 재생 위치는 아직 10.0초 그대로인 상황 (이동이 덜 끝남).
    Duration last = Duration.zero;
    for (int i = 0; i < 5; i++) {
      last = press(current: s(10));
    }
    expect(last, s(5));
  });

  test('재생 중 옛 위치가 조금 흘러도 목표에서 누적 (앞으로 10초 × 3 = 30초)', () {
    expect(press(current: s(100), forward: true, step: 10), s(110));
    // 이동이 끝나기 전 옛 위치(100.2초)가 들어와도 목표를 버리지 않는다.
    seek.onPosition(s(100.2));
    expect(press(current: s(100.2), forward: true, step: 10), s(120));
    seek.onPosition(s(100.4));
    expect(press(current: s(100.4), forward: true, step: 10), s(130));
  });

  test('앞으로 이동 중 목표 바로 앞의 옛 위치로는 도착 처리하지 않는다', () {
    press(current: s(10), forward: true); // 목표 11.0
    seek.onPosition(s(10.9)); // 아직 도착 전
    expect(seek.pending, s(11));
  });

  test('목표에 도착하면 그다음부터는 현재 위치 기준', () {
    press(current: s(10)); // 목표 9.0
    seek.onPosition(s(9.1)); // 도착
    expect(seek.pending, isNull);
    // 재생이 흘러 12.0초가 된 뒤 누르면 12.0에서 1초 전.
    expect(press(current: s(12)), s(11));
  });

  test('3초 넘게 도착 소식이 없으면 목표를 버리고 현재 위치 기준', () {
    press(current: s(10)); // 목표 9.0, 도착 소식 없음
    now = now.add(const Duration(seconds: 4));
    expect(press(current: s(20)), s(19));
  });

  test('처음보다 앞 → 0:00.0 (F4-6)', () {
    expect(press(current: s(0.5)), Duration.zero);
    // 0에서 또 되감아도 0.
    expect(press(current: s(0.5)), Duration.zero);
  });

  test('끝보다 뒤 → 끝 바로 앞(0.1초 전)에서 멈춤 (F4-6)', () {
    expect(
      press(current: s(55), forward: true, step: 10, duration: 60),
      s(59.9),
    );
  });

  test('영상 길이를 아직 모르면(0) 끝 제한 없이 이동', () {
    expect(press(current: s(5), forward: true, step: 3, duration: 0), s(8));
  });

  test('되감기 후 앞으로를 섞어도 목표에서 누적', () {
    press(current: s(30)); // 29
    press(current: s(30)); // 28
    expect(press(current: s(30), forward: true), s(29));
  });

  test('clear() 하면 목표를 잊는다', () {
    press(current: s(10));
    seek.clear();
    expect(seek.pending, isNull);
    expect(press(current: s(50)), s(49));
  });
}
