// 시간 표시 규칙 자동 시험 (UIUX 1장, D-013).
// 폰 없이 PC에서 `dart test`로 돌린다.

// flutter_test 대신 package:test — Windows 스마트 앱 컨트롤이 flutter_tester.exe를 막아서
// `dart test`로 돌린다 (D-016). 그래서 이 시험들은 Flutter 화면 부품을 쓰지 않는 순수 Dart여야 한다.
import 'package:test/test.dart';

import 'package:langstudytool/common/time_format.dart';

void main() {
  group('formatPlayTime — 0.1초 단위 시간 표시', () {
    test('1시간 미만 영상은 분:초.0.1초', () {
      expect(
        formatPlayTime(
          const Duration(minutes: 23, seconds: 45, milliseconds: 600),
          total: const Duration(minutes: 30),
        ),
        '23:45.6',
      );
    });

    test('1시간 넘는 영상은 시:분:초.0.1초', () {
      expect(
        formatPlayTime(
          const Duration(hours: 1, minutes: 23, seconds: 45, milliseconds: 600),
          total: const Duration(hours: 2),
        ),
        '01:23:45.6',
      );
    });

    test('긴 영상의 앞부분도 시간 자리를 유지한다 (자리 수가 바뀌지 않게)', () {
      expect(
        formatPlayTime(
          const Duration(seconds: 5),
          total: const Duration(hours: 1, minutes: 40),
        ),
        '00:00:05.0',
      );
    });

    test('0.1초 아래는 반올림하지 않고 버린다', () {
      expect(
        formatPlayTime(
          const Duration(seconds: 12, milliseconds: 960),
          total: const Duration(minutes: 1),
        ),
        '00:12.9',
      );
    });

    test('1초 이동이 눈으로 구분된다', () {
      const total = Duration(minutes: 10);
      expect(
        formatPlayTime(const Duration(seconds: 60), total: total),
        '01:00.0',
      );
      expect(
        formatPlayTime(const Duration(seconds: 59), total: total),
        '00:59.0',
      );
    });

    test('음수는 0으로', () {
      expect(formatPlayTime(const Duration(milliseconds: -500)), '00:00.0');
    });
  });
}
