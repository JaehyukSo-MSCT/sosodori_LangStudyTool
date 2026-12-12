import '../subtitle_track.dart';
import 'text_cleanup.dart';

/// ASS · SSA 자막 읽기 (F5-4, D-005).
///
/// ```
/// [Events]
/// Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
/// Dialogue: 0,0:00:01.00,0:00:03.50,Default,,0,0,0,,{\i1}안녕{\i0}\N두 번째 줄
/// ```
/// - SSA는 첫 칸이 `Marked=0`인 것만 다르고 나머지는 같아서 하나로 읽는다.
/// - 칸 순서는 `Format:` 줄을 보고 정한다 (파일마다 다를 수 있어서). 없으면 표준 순서.
/// - 글자(Text)는 **맨 마지막 칸**이라 그 안의 쉼표는 글자의 일부다.
/// - 꾸밈(`{\...}` 색·위치·효과)은 글자만 남기고 뺀다 (ARCHITECTURE 3-3).
///   `\N`·`\n` = 줄바꿈, `\h` = 띄어쓰기.
/// - `Comment:` 줄과 그림 그리기 줄(`{\p1}`)은 보여 줄 글자가 아니라서 건너뛴다.
///
/// 한 파일 = 문장 목록 하나. (스타일별로 언어를 나눈 파일도 있지만 흔치 않아 나중에 필요하면 나눈다.)
class AssParser {
  static final RegExp _time = RegExp(
    r'^(\d+):(\d{1,2}):(\d{1,2})[.:](\d{1,3})$',
  );
  static final RegExp _drawing = RegExp(r'\{[^}]*\\p[1-9]');

  /// 문장이 없으면 null.
  SubtitleTrack? parse(String source, {String label = ''}) {
    final List<String> lines = source
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n');

    bool inEvents = false;
    List<String> format = _defaultFormat;
    final List<SubtitleCue> cues = [];

    for (final String raw in lines) {
      final String line = raw.trim();
      if (line.startsWith('[')) {
        inEvents = line.toLowerCase() == '[events]';
        continue;
      }
      if (!inEvents) continue;

      final String lower = line.toLowerCase();
      if (lower.startsWith('format:')) {
        format = line
            .substring(7)
            .split(',')
            .map((f) => f.trim().toLowerCase())
            .toList();
        continue;
      }
      if (!lower.startsWith('dialogue:')) continue;

      final SubtitleCue? cue = _cue(line.substring(9), format);
      if (cue != null) cues.add(cue);
    }
    if (cues.isEmpty) return null;
    return SubtitleTrack(label: label, cues: cues);
  }

  static const List<String> _defaultFormat = [
    'layer',
    'start',
    'end',
    'style',
    'name',
    'marginl',
    'marginr',
    'marginv',
    'effect',
    'text',
  ];

  SubtitleCue? _cue(String body, List<String> format) {
    final int startAt = format.indexOf('start');
    final int endAt = format.indexOf('end');
    final int textAt = format.indexOf('text');
    if (startAt < 0 || endAt < 0 || textAt != format.length - 1) return null;

    // 마지막 칸(글자) 앞까지만 쉼표로 나눈다 — 글자 안의 쉼표를 지키려고.
    final List<String> fields = [];
    String rest = body;
    for (int i = 0; i < format.length - 1; i++) {
      final int comma = rest.indexOf(',');
      if (comma < 0) return null;
      fields.add(rest.substring(0, comma).trim());
      rest = rest.substring(comma + 1);
    }
    fields.add(rest);

    final Duration? start = _duration(fields[startAt]);
    final Duration? end = _duration(fields[endAt]);
    if (start == null || end == null || end <= start) return null;

    final String rawText = fields[textAt];
    if (_drawing.hasMatch(rawText)) return null;
    final String text = cleanSubtitleMarkup(
      rawText
          .replaceAll(r'\N', '\n')
          .replaceAll(r'\n', '\n')
          .replaceAll(r'\h', ' '),
      html: false,
    );
    if (text.isEmpty) return null;
    return SubtitleCue(start: start, end: end, text: text);
  }

  /// `0:00:01.50` (시:분:초.백분의1초). 자리가 3개면 1/1000초로 본다.
  Duration? _duration(String s) {
    final RegExpMatch? m = _time.firstMatch(s.trim());
    if (m == null) return null;
    final String frac = m.group(4)!;
    final int ms = frac.length == 3
        ? int.parse(frac)
        : int.parse(frac.padRight(2, '0')) * 10;
    return Duration(
      hours: int.parse(m.group(1)!),
      minutes: int.parse(m.group(2)!),
      seconds: int.parse(m.group(3)!),
      milliseconds: ms,
    );
  }
}
