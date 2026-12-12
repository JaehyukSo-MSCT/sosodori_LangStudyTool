// 자막 설정 규칙: 켜기/끄기, 언어, 싱크 0.1초 단위, 직접 입력 (F5-1·F5-7·F6).
// D-016: flutter_test 대신 package:test.
import 'package:test/test.dart';

import 'package:langstudytool/features/player/subtitles/subtitle_settings.dart';
import 'package:langstudytool/features/player/subtitles/subtitle_track.dart';

Duration ms(int v) => Duration(milliseconds: v);

SubtitleTrack track(String label) => SubtitleTrack(
  label: label,
  cues: [SubtitleCue(start: ms(0), end: ms(1000), text: label)],
);

void main() {
  test('처음엔 켜짐, 한 번 누르면 꺼짐, 또 누르면 켜짐 (F5-1)', () {
    const SubtitleSettings s = SubtitleSettings();
    expect(s.enabled, isTrue);
    expect(s.toggled().enabled, isFalse);
    expect(s.toggled().toggled().enabled, isTrue);
  });

  test('언어: 하나뿐이면 고르기 숨김, 둘이면 보임, 고른 언어로 (F5-7)', () {
    final SubtitleSettings one = const SubtitleSettings().withTracks([
      track('Korean'),
    ]);
    expect(one.hasLanguageChoice, isFalse);
    final SubtitleSettings two = const SubtitleSettings().withTracks([
      track('Korean'),
      track('English'),
    ]);
    expect(two.hasLanguageChoice, isTrue);
    expect(two.track!.label, 'Korean');
    expect(two.withTrackIndex(1).track!.label, 'English');
    expect(two.withTrackIndex(9).track!.label, 'English'); // 넘치면 마지막
    expect(const SubtitleSettings().track, isNull);
  });

  test('싱크 버튼: −0.1을 세 번 누르면 정확히 −0.3초, 찌꺼기 없음 (F6-1)', () {
    SubtitleSettings s = const SubtitleSettings();
    for (int i = 0; i < 3; i++) {
      s = s.nudged(ms(-100));
    }
    expect(s.offset, ms(-300));
    s = s.nudged(const Duration(seconds: 1)).nudged(ms(100));
    expect(s.offset, ms(800));
  });

  test('싱크는 0.1초 단위로 맞추고 ±10분을 넘지 않는다', () {
    expect(const SubtitleSettings().withOffset(ms(1234)).offset, ms(1200));
    expect(const SubtitleSettings().withOffset(ms(-1250)).offset, ms(-1300));
    expect(
      const SubtitleSettings().withOffset(const Duration(hours: 1)).offset,
      SubtitleSettings.maxOffset,
    );
  });

  test('싱크 표시 글자: +1.2초 / −0.5초 / 0.0초 (F6-4)', () {
    expect(formatSubtitleOffset(ms(1200)), '+1.2초');
    expect(formatSubtitleOffset(ms(-500)), '−0.5초');
    expect(formatSubtitleOffset(ms(-12300)), '−12.3초');
    expect(formatSubtitleOffset(Duration.zero), '0.0초');
  });

  test('직접 입력 읽기 (F6-2)', () {
    expect(parseSubtitleOffset('-2.3'), ms(-2300));
    expect(parseSubtitleOffset('+1'), ms(1000));
    expect(parseSubtitleOffset(' 1,5 '), ms(1500));
    expect(parseSubtitleOffset('−0.4'), ms(-400));
    expect(parseSubtitleOffset('2초'), ms(2000));
    expect(parseSubtitleOffset('.5'), ms(500));
    expect(parseSubtitleOffset(''), isNull);
    expect(parseSubtitleOffset('abc'), isNull);
    expect(parseSubtitleOffset('1.2.3'), isNull);
    expect(parseSubtitleOffset('-'), isNull);
  });

  test('다른 값을 바꿔도 나머지는 그대로', () {
    final SubtitleSettings s = const SubtitleSettings()
        .withTracks([track('a'), track('b')])
        .withTrackIndex(1)
        .withSize(SubtitleSize.large)
        .nudged(ms(700))
        .toggled();
    expect(s.track!.label, 'b');
    expect(s.size, SubtitleSize.large);
    expect(s.offset, ms(700));
    expect(s.enabled, isFalse);
  });
}
