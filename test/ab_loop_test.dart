import 'dart:convert';

import 'package:langstudytool/common/saved_settings.dart';
import 'package:langstudytool/common/time_format.dart';
import 'package:langstudytool/features/player/loop/ab_loop.dart';
import 'package:test/test.dart';

/// 구간 반복 A-B 규칙 (F7, D-007·D-011·D-013·D-014).
void main() {
  Duration s(double seconds) =>
      Duration(milliseconds: (seconds * 1000).round());
  const Duration total = Duration(minutes: 10);

  /// A=10초, B=15초, 반복 중.
  AbLoop looping({LoopCount count = LoopCount.infinite}) =>
      (const AbLoop().quickPress(s(10), duration: total) as AbLoop)
              .withCount(count)
              .quickPress(s(15), duration: total)
          as AbLoop;

  group('[A-B] 빠른 지정 (D-013)', () {
    test('1번 = A, 2번 = B와 바로 반복, 3번 = 해제', () {
      AbLoop loop = const AbLoop();
      expect(loop.nextQuickAction, QuickAction.setA);

      loop = loop.quickPress(s(12.34), duration: total) as AbLoop;
      expect(loop.a, s(12.3)); // 0.1초 단위로
      expect(loop.b, isNull);
      expect(loop.enabled, isFalse);
      expect(loop.nextQuickAction, QuickAction.setB);

      loop = loop.quickPress(s(17), duration: total) as AbLoop;
      expect(loop.b, s(17));
      expect(loop.enabled, isTrue);
      expect(loop.heard, 1);
      expect(loop.nextQuickAction, QuickAction.clear);

      loop = loop.quickPress(s(20), duration: total) as AbLoop;
      expect(loop.a, isNull);
      expect(loop.b, isNull);
      expect(loop.enabled, isFalse);
    });

    test('B가 A보다 앞이면 오류, A는 그대로 (F7-5)', () {
      final AbLoop withA = const AbLoop().quickPress(s(30)) as AbLoop;
      expect(withA.quickPress(s(25)), LoopError.bBeforeA);
      expect(withA.quickPress(s(30.1)), LoopError.bBeforeA); // 너무 짧음
      expect(withA.a, s(30));
    });

    test('해제해도 반복 횟수는 남음', () {
      final AbLoop loop = looping(count: LoopCount.five);
      final AbLoop cleared = loop.quickPress(s(1)) as AbLoop;
      expect(cleared.count, LoopCount.five);
    });
  });

  group('미세 조정 · 직접 정하기 (F7-3·F7-4)', () {
    test('A·B를 ±0.1초로 옮김', () {
      final AbLoop loop = looping();
      final AbLoop moved = loop.withA(loop.a! + s(0.1)) as AbLoop;
      expect(moved.a, s(10.1));
      expect((moved.withB(loop.b! - s(1)) as AbLoop).b, s(14));
    });

    test('A를 B 뒤로 옮길 수 없음', () {
      expect(looping().withA(s(16)), LoopError.bBeforeA);
    });

    test('A 없이 B를 정할 수 없음', () {
      expect(const AbLoop().withB(s(5)), LoopError.noA);
    });

    test('영상 밖은 영상 안으로 맞춤', () {
      final AbLoop loop = const AbLoop().withA(s(-3)) as AbLoop;
      expect(loop.a, Duration.zero);
      expect((loop.withB(s(999), duration: total) as AbLoop).b, total);
    });
  });

  group('B에 닿으면 A로 (F7-6·F7-11)', () {
    test('재생으로 B를 지나가면 A로, 몇 번째인지 셈', () {
      final LoopStep step = looping().onPosition(
        previous: s(14.95),
        current: s(15.02),
      );
      expect(step, isA<LoopJumpToA>());
      expect((step as LoopJumpToA).loop.heard, 2);
    });

    test('B 앞에서는 아무것도 안 함', () {
      expect(
        looping().onPosition(previous: s(14.8), current: s(14.9)),
        isA<LoopNothing>(),
      );
    });

    test('3배 속도의 위치 알림 간격(0.3초)이어도 B를 지나면 A로', () {
      expect(
        looping().onPosition(previous: s(14.8), current: s(15.1)),
        isA<LoopJumpToA>(),
      );
    });

    test('앞으로 버튼으로 B를 훌쩍 넘으면 끌려오지 않음', () {
      expect(
        looping().onPosition(previous: s(13), current: s(18)),
        isA<LoopNothing>(),
      );
    });

    test('구간 앞으로 되감아도 반복은 켜진 채 — 다시 B에 닿으면 A로 (D-011)', () {
      final AbLoop loop = looping();
      // 되감기로 5초에 갔다가 재생으로 B까지 옴
      expect(
        loop.onPosition(previous: s(12), current: s(5)),
        isA<LoopNothing>(),
      );
      expect(loop.enabled, isTrue);
      expect(
        loop.onPosition(previous: s(14.97), current: s(15.03)),
        isA<LoopJumpToA>(),
      );
    });

    test('꺼져 있으면 B를 지나가도 그대로', () {
      expect(
        looping().stopped().onPosition(previous: s(14.9), current: s(15.1)),
        isA<LoopNothing>(),
      );
    });
  });

  group('반복 횟수 (F7-12, D-014)', () {
    test('3회: 세 번 듣고 꺼지며 B 뒤로 이어짐', () {
      AbLoop loop = looping(count: LoopCount.three);
      expect(loop.progressLabel, '1 / 3회');
      for (int i = 0; i < 2; i++) {
        final LoopStep step = loop.onPosition(
          previous: s(14.9),
          current: s(15),
        );
        loop = (step as LoopJumpToA).loop;
      }
      expect(loop.progressLabel, '3 / 3회');
      final LoopStep last = loop.onPosition(previous: s(14.9), current: s(15));
      expect(last, isA<LoopFinished>());
      final AbLoop done = (last as LoopFinished).loop;
      expect(done.enabled, isFalse);
      expect(done.a, s(10)); // A·B 값은 남음
      expect(done.b, s(15));
    });

    test('무한은 끝나지 않음, "n회째"', () {
      AbLoop loop = looping();
      for (int i = 0; i < 50; i++) {
        loop = (loop.onPosition(
          previous: s(14.9),
          current: s(15),
        ) as LoopJumpToA).loop;
      }
      expect(loop.enabled, isTrue);
      expect(loop.progressLabel, '51회째');
    });

    test('처음 값은 무한', () {
      expect(const AbLoop().count, LoopCount.infinite);
    });

    test('다시 켜면 첫 번째부터 셈', () {
      final AbLoop loop = (looping(
        count: LoopCount.five,
      ).onPosition(previous: s(14.9), current: s(15)) as LoopJumpToA).loop;
      expect(loop.heard, 2);
      expect(loop.stopped().started().heard, 1);
    });
  });

  group('영상마다 저장 (F7-10)', () {
    test('썼다 읽으면 그대로 (몇 번째인지는 1로)', () {
      final AbLoop loop = looping(count: LoopCount.ten);
      final AbLoop back = AbLoop.fromJson(
        jsonDecode(jsonEncode(loop.toJson())),
      );
      expect(back, loop);
    });

    test('VideoPrefs 안에 함께 저장', () {
      final VideoPrefs p = VideoPrefs(loop: looping());
      expect(VideoPrefs.fromJson(jsonDecode(jsonEncode(p.toJson()))), p);
      expect(VideoPrefs.fromJson({'trackIndex': 1}).loop, const AbLoop());
    });

    test('망가진 값: B가 A보다 앞이면 B를 버리고 반복은 끔', () {
      final AbLoop loop = AbLoop.fromJson({
        'aMs': 9000,
        'bMs': 3000,
        'enabled': true,
        'count': '없는횟수',
      });
      expect(loop.a, s(9));
      expect(loop.b, isNull);
      expect(loop.enabled, isFalse);
      expect(loop.count, LoopCount.infinite);
    });
  });

  group('시간 직접 입력 읽기 (F7-3)', () {
    test('콜론 형식', () {
      expect(parsePlayTime('00:12:03.5'), s(723.5));
      expect(parsePlayTime('1:02:03.4'), s(3723.4));
      expect(parsePlayTime('12:03.5'), s(723.5));
      expect(parsePlayTime('12:03'), s(723));
      expect(parsePlayTime(' 3,5 '), s(3.5));
      expect(parsePlayTime('75.5'), s(75.5));
    });

    test('숫자만 — 끝에서부터 0.1초·초·분·시', () {
      expect(parsePlayTime('12035'), s(723.5));
      expect(parsePlayTime('112035'), s(4323.5));
      expect(parsePlayTime('35'), s(3.5));
    });

    test('0.1초 아래는 버림', () {
      expect(parsePlayTime('1.29'), s(1.2));
    });

    test('틀린 입력은 null', () {
      for (final String bad in [
        '',
        'abc',
        '12:75',
        '1:60:00',
        '1:2:3:4',
        '-3',
      ]) {
        expect(parsePlayTime(bad), isNull, reason: bad);
      }
      expect(parsePlayTime('9975'), isNull); // 숫자만인데 초가 97
    });
  });
}
