// ASS · SSA · SUB · TXT 자막 읽기 (F5-4). 시험용 글은 모두 직접 쓴 것.
// D-016: flutter_test 대신 package:test.
import 'package:test/test.dart';

import 'package:langstudytool/features/player/subtitles/parsers/ass_parser.dart';
import 'package:langstudytool/features/player/subtitles/parsers/sub_txt_parser.dart';
import 'package:langstudytool/features/player/subtitles/subtitle_loader.dart';
import 'package:langstudytool/features/player/subtitles/subtitle_track.dart';

Duration ms(int v) => Duration(milliseconds: v);

const String sampleAss = r'''
[Script Info]
Title: 시험
ScriptType: v4.00+

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour
Style: Default,Arial,20,&H00FFFFFF

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:01.00,0:00:03.50,Default,,0,0,0,,{\i1}안녕,{\i0} 반가워\N둘째 줄
Comment: 0,0:00:02.00,0:00:04.00,Default,,0,0,0,,보이면 안 됨
Dialogue: 0,0:00:05.5,0:00:07.25,Default,,0,0,0,,{\pos(10,10)}세\h번째
Dialogue: 0,0:00:08.00,0:00:09.00,Default,,0,0,0,,{\p1}m 0 0 l 100 0 100 100{\p0}
Dialogue: 0,1:02:03.04,1:02:05.00,Default,,0,0,0,,한 시간 넘음
''';

void main() {
  group('ASS · SSA', () {
    test('시각·줄바꿈(\\N)·꾸밈 빼기·글자 안 쉼표 지키기', () {
      final SubtitleTrack t = AssParser().parse(sampleAss, label: 'a.ass')!;
      expect(t.textAt(ms(1000)), '안녕, 반가워\n둘째 줄');
      expect(t.textAt(ms(3499)), '안녕, 반가워\n둘째 줄');
      expect(t.textAt(ms(3500)), isNull);
      expect(t.textAt(ms(5500)), '세 번째'); // 5.5 = 5.50초, \h = 띄어쓰기
      expect(t.textAt(ms(7249)), '세 번째');
      expect(t.textAt(ms(7250)), isNull);
    });

    test('Comment 줄과 그림 그리기 줄은 문장이 아니다', () {
      final SubtitleTrack t = AssParser().parse(sampleAss)!;
      expect(t.cues.map((c) => c.text), isNot(contains('보이면 안 됨')));
      expect(t.textAt(ms(8500)), isNull);
      expect(t.cues, hasLength(3));
    });

    test('1시간 넘는 시각', () {
      final SubtitleTrack t = AssParser().parse(sampleAss)!;
      expect(
        t.textAt(
          const Duration(hours: 1, minutes: 2, seconds: 3, milliseconds: 40),
        ),
        '한 시간 넘음',
      );
    });

    test('SSA: 첫 칸이 Marked, 칸 순서는 Format 줄대로', () {
      const String ssa = '''
[Events]
Format: Marked, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: Marked=0,0:00:02.00,0:00:04.00,Default,,0000,0000,0000,,옛 SSA 자막
''';
      final SubtitleTrack t = AssParser().parse(ssa)!;
      expect(t.textAt(ms(2000)), '옛 SSA 자막');
    });
  });

  group('SUB · TXT', () {
    test('MicroDVD: 파일에 적힌 초당 장면 수(25)로 시각 계산, | 줄바꿈, 꾸밈 빼기', () {
      const String sub = '''
{1}{1}25
{25}{75}{y:i}안녕|/둘째 줄
{100}{150}셋
''';
      final SubtitleTrack t = SubTxtParser().parse(sub)!;
      expect(t.cues.first.start, ms(1000)); // 25 ÷ 25 = 1초
      expect(t.cues.first.end, ms(3000));
      expect(t.textAt(ms(1000)), '안녕\n둘째 줄');
      expect(t.textAt(ms(4000)), '셋');
    });

    test('MicroDVD: 초당 장면 수가 없으면 넘겨받은 값(기본 23.976)', () {
      const String sub = '{24}{48}하나\n';
      final SubtitleTrack a = SubTxtParser().parse(sub)!;
      expect(a.cues.first.start.inMilliseconds, 1001); // 24 ÷ 23.976
      final SubtitleTrack b = SubTxtParser().parse(sub, fps: 24)!;
      expect(b.cues.first.start, ms(1000));
    });

    test('SubViewer: 시각 줄 + 글자 줄, [br] 줄바꿈, 머리말 무시', () {
      const String sub = '''
[INFORMATION]
[TITLE]시험
[END INFORMATION]

00:00:01.00,00:00:03.50
하나[br]둘째 줄

00:00:05.20,00:00:06.00
둘
''';
      final SubtitleTrack t = SubTxtParser().parse(sub)!;
      expect(t.textAt(ms(1000)), '하나\n둘째 줄');
      expect(t.textAt(ms(3500)), isNull);
      expect(t.textAt(ms(5200)), '둘');
    });

    test('TMPlayer TXT: 다음 문장까지, 빈 줄은 끝 표시, 최대 5초', () {
      const String txt = '''
00:00:01:하나|둘째 줄
00:00:03=둘
00:00:04:
00:00:10:마지막
''';
      final SubtitleTrack t = SubTxtParser().parse(txt)!;
      expect(t.textAt(ms(1000)), '하나\n둘째 줄');
      expect(t.textAt(ms(2999)), '하나\n둘째 줄');
      expect(t.textAt(ms(3000)), '둘');
      expect(t.textAt(ms(4000)), isNull); // 빈 글자 = 끝
      expect(t.textAt(ms(14999)), '마지막');
      expect(t.textAt(ms(15000)), isNull); // 5초 뒤 사라짐
    });
  });

  group('형식 고르기 (새 형식)', () {
    const SubtitleLoader loader = SubtitleLoader();

    test('ASS 글자 안에 --> 가 있어도 ASS로', () {
      const String ass = '''
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:01.00,0:00:02.00,Default,,0,0,0,,가 --> 나
''';
      final List<SubtitleTrack> tracks = loader.parseText(
        ass,
        fileName: 'x.ass',
      );
      expect(tracks.single.textAt(ms(1500)), '가 --> 나');
      expect(tracks.single.label, 'x.ass');
    });

    test('.txt 안이 MicroDVD·TMPlayer면 읽고, 영상 장면 수를 넘길 수 있다', () {
      expect(
        loader.parseText('{48}{96}하나', fps: 24).single.textAt(ms(2000)),
        '하나',
      );
      expect(loader.parseText('00:00:01:하나').single.textAt(ms(1000)), '하나');
    });
  });
}
