import 'dart:convert';

import 'package:langstudytool/common/playback_speed.dart';
import 'package:langstudytool/common/saved_settings.dart';
import 'package:test/test.dart';

/// 재생 속도 규칙 (F8, D-006·D-013).
void main() {
  test('속도는 다섯 가지뿐 (D-006)', () {
    expect(kPlaybackSpeeds, [1.0, 1.5, 2.0, 2.5, 3.0]);
  });

  test('누를 때마다 다음 속도, 3배 다음은 1배 (F8-1)', () {
    double s = 1.0;
    final List<double> seen = [];
    for (int i = 0; i < 6; i++) {
      s = nextSpeed(s);
      seen.add(s);
    }
    expect(seen, [1.5, 2.0, 2.5, 3.0, 1.0, 1.5]);
  });

  test('목록에 없는 값에서 누르면 1배', () {
    expect(nextSpeed(1.25), 1.0);
  });

  test('표시: 1배 · 1.5배 · 2배 · 2.5배 · 3배', () {
    expect(kPlaybackSpeeds.map(formatSpeed), [
      '1배',
      '1.5배',
      '2배',
      '2.5배',
      '3배',
    ]);
  });

  group('저장 (F8-4)', () {
    test('앱 전체 값으로 썼다 읽으면 그대로', () {
      const AppPrefs p = AppPrefs(speed: 2.5);
      expect(AppPrefs.fromJson(jsonDecode(jsonEncode(p.toJson()))), p);
    });

    test('JSON의 정수 2도 2배로 읽음', () {
      expect(AppPrefs.fromJson({'speed': 2}).speed, 2.0);
    });

    test('처음값과 이상한 값은 1배', () {
      expect(const AppPrefs().speed, 1.0);
      expect(AppPrefs.fromJson({'stepSeconds': 3}).speed, 1.0);
      expect(AppPrefs.fromJson({'speed': 1.25}).speed, 1.0);
      expect(AppPrefs.fromJson({'speed': '빠르게'}).speed, 1.0);
      expect(AppPrefs.fromJson({'speed': -2}).speed, 1.0);
    });
  });
}
