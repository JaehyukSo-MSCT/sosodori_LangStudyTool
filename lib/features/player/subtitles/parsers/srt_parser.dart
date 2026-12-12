import '../subtitle_track.dart';
import 'text_cleanup.dart';

/// SRT · VTT 자막 읽기 (F5-4, D-005).
///
/// 두 형식은 모양이 거의 같아서 하나로 읽는다.
/// ```
/// 1                                  ← 번호 (VTT는 없거나 이름)
/// 00:00:01,000 --> 00:00:03,500      ← SRT는 쉼표, VTT는 점. VTT는 시(hh)를 빼기도 함
/// 안녕하세요
/// ```
/// VTT 머리말(`WEBVTT`)·메모(`NOTE`)·꾸밈 블록(`STYLE`)은 건너뛴다.
class SrtParser {
  static final RegExp _time = RegExp(
    r'(?:(\d+):)?(\d{1,2}):(\d{1,2})[,.](\d{1,3})\s*-->\s*'
    r'(?:(\d+):)?(\d{1,2}):(\d{1,2})[,.](\d{1,3})',
  );

  /// 자막 글자를 문장 목록 하나로. 문장이 없으면 null.
  SubtitleTrack? parse(String source, {String label = ''}) {
    final String text = source
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceFirst('﻿', '');
    final List<SubtitleCue> cues = [];

    for (final String block in text.split(RegExp(r'\n[ \t]*\n'))) {
      final List<String> lines = block.split('\n');
      final int timeLine = lines.indexWhere((l) => _time.hasMatch(l));
      if (timeLine < 0) continue; // 머리말·NOTE·STYLE·깨진 블록
      final RegExpMatch m = _time.firstMatch(lines[timeLine])!;
      final Duration start = _duration(m, 1);
      final Duration end = _duration(m, 5);
      final String body = cleanSubtitleMarkup(
        lines.sublist(timeLine + 1).join('\n'),
        html: false,
      );
      if (body.isEmpty || end <= start) continue;
      cues.add(SubtitleCue(start: start, end: end, text: body));
    }
    if (cues.isEmpty) return null;
    return SubtitleTrack(label: label, cues: cues);
  }

  Duration _duration(RegExpMatch m, int first) {
    final int h = int.parse(m.group(first) ?? '0');
    final int min = int.parse(m.group(first + 1)!);
    final int sec = int.parse(m.group(first + 2)!);
    // "1,5"처럼 자리가 모자란 밀리초는 뒤를 0으로 채운다 (5 → 500ms).
    final int ms = int.parse(m.group(first + 3)!.padRight(3, '0'));
    return Duration(hours: h, minutes: min, seconds: sec, milliseconds: ms);
  }
}
