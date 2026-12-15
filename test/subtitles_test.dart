// 자막 읽기 자동 시험 (F5-4·F5-6·F5-7, D-005·D-012).
// 시험용 자막은 여기서 직접 쓴 짧은 문장이다 (저작권 있는 영화 자막을 쓰지 않음, CLAUDE.md 4장).
// `dart test`로 돌린다 (D-016).

import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'package:langstudytool/features/player/subtitles/parsers/smi_parser.dart';
import 'package:langstudytool/features/player/subtitles/parsers/srt_parser.dart';
import 'package:langstudytool/features/player/subtitles/subtitle_decoder.dart';
import 'package:langstudytool/features/player/subtitles/subtitle_loader.dart';
import 'package:langstudytool/features/player/subtitles/subtitle_track.dart';

Duration ms(int v) => Duration(milliseconds: v);

const String twoLanguageSmi = '''
<SAMI>
<HEAD>
<TITLE>test</TITLE>
<STYLE TYPE="text/css">
<!--
P { margin-left:8pt; }
.KRCC { Name:Korean; lang:ko-KR; SAMIType:CC; }
.ENCC { Name:English; lang:en-US; SAMIType:CC; }
-->
</STYLE>
</HEAD>
<BODY>
<SYNC Start=1000><P Class=KRCC>안녕하세요.<br>반갑습니다.
<SYNC Start=1000><P Class=ENCC>Hello.<BR>Nice to meet you.
<SYNC Start=3500><P Class=KRCC>&nbsp;
<SYNC Start=3500><P Class=ENCC>&nbsp;
<SYNC Start=5000><P Class=KRCC><font color="#ffff00">오늘</font> 날씨가
좋네요.
<SYNC Start=5000><P Class=ENCC>Nice weather &amp; sun.
<SYNC Start=8000><P Class=KRCC>&nbsp;
</BODY>
</SAMI>
''';

void main() {
  group('SMI', () {
    late List<SubtitleTrack> tracks;
    setUp(() => tracks = SmiParser().parse(twoLanguageSmi));

    test('언어별로 나뉘고 STYLE의 이름이 붙는다 (F5-7)', () {
      expect(tracks.map((t) => t.label), containsAll(['Korean', 'English']));
    });

    test('<br>은 줄바꿈, 원본 줄바꿈은 띄어쓰기, 꾸밈 태그·&nbsp;는 빠진다', () {
      final SubtitleTrack ko = tracks.firstWhere((t) => t.label == 'Korean');
      expect(ko.cues.length, 2);
      expect(ko.cues[0].text, '안녕하세요.\n반갑습니다.');
      expect(ko.cues[1].text, '오늘 날씨가 좋네요.');
      final SubtitleTrack en = tracks.firstWhere((t) => t.label == 'English');
      expect(en.cues[1].text, 'Nice weather & sun.');
    });

    test('문장 끝 = 다음 SYNC, 마지막 문장은 5초', () {
      final SubtitleTrack ko = tracks.firstWhere((t) => t.label == 'Korean');
      expect(ko.cues[0].start, ms(1000));
      expect(ko.cues[0].end, ms(3500));
      expect(ko.cues[1].end, ms(8000));
      final SubtitleTrack en = tracks.firstWhere((t) => t.label == 'English');
      expect(en.cues[1].end, ms(5000 + 5000)); // 끝 표시 없음 → 5초
    });

    test('제 시간에 나오고 사라진다', () {
      final SubtitleTrack ko = tracks.firstWhere((t) => t.label == 'Korean');
      expect(ko.textAt(ms(999)), isNull);
      expect(ko.textAt(ms(1000)), '안녕하세요.\n반갑습니다.');
      expect(ko.textAt(ms(3499)), isNotNull);
      expect(ko.textAt(ms(3500)), isNull);
      expect(ko.textAt(ms(6000)), '오늘 날씨가 좋네요.');
    });

    test('엉성한 SMI: 따옴표·소문자·P 없음·클래스 없음도 읽는다', () {
      const String messy = '''
<sync start="500">첫 문장
<SYNC START = 2000 >두번째
<sync Start=4000>&nbsp;''';
      final List<SubtitleTrack> t = SmiParser().parse(messy);
      expect(t, hasLength(1));
      expect(t.single.cues.map((c) => c.text), ['첫 문장', '두번째']);
      expect(t.single.cues[1].end, ms(4000));
    });

    test('같은 시각이 두 번이면 뒤의 것을 쓴다', () {
      const String dup = '''
<SYNC Start=1000><P Class=KRCC>틀린 문장
<SYNC Start=1000><P Class=KRCC>고친 문장
<SYNC Start=2000><P Class=KRCC>&nbsp;''';
      final SubtitleTrack t = SmiParser().parse(dup).single;
      expect(t.cues.map((c) => c.text), ['고친 문장']);
    });
  });

  group('SRT · VTT', () {
    test('SRT 기본 + 기울임 태그 빠짐 + 여러 줄', () {
      const String srt =
          '1\r\n00:00:01,000 --> 00:00:02,500\r\n<i>첫 줄</i>\r\n둘째 줄\r\n\r\n'
          '2\r\n00:00:03,000 --> 00:00:04,000\r\n{\\an8}위쪽 문장\r\n';
      final SubtitleTrack t = SrtParser().parse(srt)!;
      expect(t.cues, hasLength(2));
      expect(t.cues[0].text, '첫 줄\n둘째 줄');
      expect(t.cues[0].end, ms(2500));
      expect(t.cues[1].text, '위쪽 문장');
    });

    test('1시간 넘는 시각', () {
      const String srt = '7\n01:02:03,040 --> 01:02:05,000\nlate\n';
      expect(
        SrtParser().parse(srt)!.cues.single.start,
        const Duration(hours: 1, minutes: 2, seconds: 3, milliseconds: 40),
      );
    });

    test('VTT: 머리말·NOTE 건너뜀, 점 구분, 시 생략, 위치 설정 무시', () {
      const String vtt =
          'WEBVTT\n\nNOTE 메모입니다\n\n'
          'intro\n00:01.000 --> 00:02.000 align:start\n문장 하나\n\n'
          '00:00:03.000 --> 00:00:04.500\n문장 둘\n';
      final SubtitleTrack t = SrtParser().parse(vtt)!;
      expect(t.cues.map((c) => c.text), ['문장 하나', '문장 둘']);
      expect(t.cues[0].start, ms(1000));
      expect(t.cues[1].end, ms(4500));
    });
  });

  group('문장 찾기 · 싱크', () {
    final SubtitleTrack t = SubtitleTrack(
      label: 't',
      cues: [
        SubtitleCue(start: ms(1000), end: ms(2000), text: 'A'),
        SubtitleCue(start: ms(5000), end: ms(9000), text: 'B'),
        SubtitleCue(start: ms(6000), end: ms(7000), text: 'C'), // B와 겹침
      ],
    );

    test('겹친 문장은 함께 보인다', () {
      expect(t.textAt(ms(6500)), 'B\nC');
      expect(t.textAt(ms(7500)), 'B');
    });

    test('싱크 +1.2초(자막 늦게) → 1.2초 늦게 나온다', () {
      const Duration later = Duration(milliseconds: 1200);
      expect(t.textAt(ms(1100), offset: later), isNull);
      expect(t.textAt(ms(2200), offset: later), 'A');
    });

    test('싱크 −0.5초(자막 빠르게) → 0.5초 일찍 나온다', () {
      expect(t.textAt(ms(500), offset: ms(-500)), 'A');
    });
  });

  group('글자 인코딩 판별 (F5-6)', () {
    test('BOM 있는 UTF-8', () {
      final Uint8List bytes = Uint8List.fromList([
        0xEF,
        0xBB,
        0xBF,
        ...utf8.encode('한글'),
      ]);
      expect(const SubtitleDecoder().decode(bytes), '한글');
    });

    test('BOM 없는 UTF-8', () {
      expect(
        const SubtitleDecoder().decode(
          Uint8List.fromList(utf8.encode('한글 자막')),
        ),
        '한글 자막',
      );
    });

    test('UTF-16 LE (BOM 있음)', () {
      // "가" = U+AC00 → LE: 00 AC
      expect(
        const SubtitleDecoder().decode(
          Uint8List.fromList([0xFF, 0xFE, 0x00, 0xAC]),
        ),
        '가',
      );
    });

    test('UTF-8이 아니면 한국 옛 방식(EUC-KR) 읽기로 넘긴다', () {
      // "가" (EUC-KR) = B0 A1 — UTF-8 규칙에 안 맞는 바이트.
      final Uint8List euckr = Uint8List.fromList([0xB0, 0xA1]);
      bool called = false;
      final SubtitleDecoder d = SubtitleDecoder(
        legacyKorean: (b) {
          called = true;
          return '가';
        },
      );
      expect(d.decode(euckr), '가');
      expect(called, isTrue);
    });

    test('EUC-KR 한글을 실제로 푼다 (D-017)', () {
      // "안녕" = BE C8 B3 E7 (EUC-KR)
      final Uint8List bytes = Uint8List.fromList([0xBE, 0xC8, 0xB3, 0xE7]);
      expect(const SubtitleDecoder().decode(bytes), '안녕');
    });

    test('설정에서 인코딩을 고르면 자동 판별 대신 그 방식으로 (S3)', () {
      // "안녕" EUC-KR 바이트를 UTF-8로 억지로 읽으면 깨짐(�), EUC-KR로 고르면 그대로
      final Uint8List euckr = Uint8List.fromList([0xBE, 0xC8, 0xB3, 0xE7]);
      expect(
        const SubtitleDecoder(encoding: SubtitleEncoding.utf8).decode(euckr),
        contains('�'),
      );
      expect(
        const SubtitleDecoder(encoding: SubtitleEncoding.cp949).decode(euckr),
        '안녕',
      );
      // 파일 맨 앞 표시(BOM)가 있으면 고른 방식보다 표시를 따른다
      final Uint8List bom = Uint8List.fromList([0xEF, 0xBB, 0xBF, 0x41]);
      expect(
        const SubtitleDecoder(encoding: SubtitleEncoding.cp949).decode(bom),
        'A',
      );
    });

    test('CP949에만 있는 드문 한글(똠)도 깨지지 않는다 (D-017)', () {
      // "똠" = 8C 63 — EUC-KR에는 없고 CP949에만 있는 글자
      final Uint8List bytes = Uint8List.fromList([0x8C, 0x63, 0xB0, 0xA1]);
      expect(const SubtitleDecoder().decode(bytes), '똠가');
    });

    test('EUC-KR SMI 파일을 통째로 읽는다 (F5-6)', () {
      // 한글 부분만 EUC-KR 바이트, 나머지는 영문 태그
      final Uint8List bytes = Uint8List.fromList([
        ...ascii.encode('<SAMI><BODY><SYNC Start=1000><P>'),
        0xBE, 0xC8, 0xB3, 0xE7, // 안녕
        ...ascii.encode('<SYNC Start=2000><P>&nbsp;</BODY></SAMI>'),
      ]);
      final List<SubtitleTrack> tracks = const SubtitleLoader().load(
        bytes,
        fileName: 'a.smi',
      );
      expect(tracks.single.textAt(const Duration(milliseconds: 1500)), '안녕');
    });
  });

  group('형식 고르기', () {
    test('내용이 SMI면 SMI로, --> 가 있으면 SRT로 (확장자보다 내용 우선)', () {
      const SubtitleLoader loader = SubtitleLoader();
      expect(loader.parseText(twoLanguageSmi, fileName: 'a.srt'), hasLength(2));
      final List<SubtitleTrack> srt = loader.parseText(
        '1\n00:00:01,000 --> 00:00:02,000\nx\n',
        fileName: r'C:\movies\a.smi',
      );
      expect(srt.single.label, 'a.smi');
    });

    test('모르는 내용이면 빈 목록', () {
      expect(const SubtitleLoader().parseText('그냥 글'), isEmpty);
    });
  });
}
