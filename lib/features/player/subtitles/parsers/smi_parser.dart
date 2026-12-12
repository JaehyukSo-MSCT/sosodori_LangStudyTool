import '../subtitle_track.dart';
import 'text_cleanup.dart';

/// SMI(SAMI) 자막 읽기 (F5-4·F5-7, D-005·D-012).
///
/// SMI 모양 (한국에서 가장 흔한 자막):
/// ```
/// <STYLE> .KRCC { Name:Korean; lang:ko-KR; } .ENCC { Name:English; lang:en-US; } </STYLE>
/// <SYNC Start=1000><P Class=KRCC>안녕하세요
/// <SYNC Start=1000><P Class=ENCC>Hello
/// <SYNC Start=3500><P Class=KRCC>&nbsp;      ← 빈 문장 = 앞 문장 끝
/// ```
/// - 한 파일에 언어가 여러 개면 `Class`(KRCC·ENCC …)별로 나눠 언어 목록을 만든다 (F5-7).
/// - 문장의 끝 = 같은 언어의 다음 SYNC 시각. 마지막 문장은 [lastCueLength]만큼 보여 준다.
/// - 실제 SMI는 형식이 엉성한 경우가 많아서(따옴표 없음, 대소문자 섞임, 닫는 태그 없음)
///   정규식을 너그럽게 쓴다.
class SmiParser {
  /// 끝 표시가 없는 마지막 문장을 보여 줄 시간.
  static const Duration lastCueLength = Duration(seconds: 5);

  static final RegExp _sync = RegExp(
    r'''<sync\b[^>]*?\bstart\s*=\s*["']?\s*(-?\d+)[^>]*>''',
    caseSensitive: false,
  );
  static final RegExp _p = RegExp(r'<p\b([^>]*)>', caseSensitive: false);
  static final RegExp _classAttr = RegExp(
    r'''\bclass\s*=\s*["']?([\w-]+)''',
    caseSensitive: false,
  );
  static final RegExp _styleRule = RegExp(
    r'\.([\w-]+)\s*\{([^}]*)\}',
    caseSensitive: false,
  );
  static final RegExp _bodyEnd = RegExp(r'</body\s*>', caseSensitive: false);

  /// SMI 글자(이미 인코딩을 풀어 둔 문자열)를 언어별 문장 목록으로 바꾼다.
  /// 문장이 하나도 없으면 빈 목록.
  List<SubtitleTrack> parse(String source) {
    final Map<String, String> classNames = _readClassNames(source);

    // 언어(클래스)별로 (시각, 글자) 표시를 모은다. 글자가 비면 "앞 문장 끝" 표시.
    final Map<String, List<_Mark>> marks = {};
    final List<RegExpMatch> syncs = _sync.allMatches(source).toList();
    int seq = 0;
    for (int i = 0; i < syncs.length; i++) {
      final RegExpMatch sync = syncs[i];
      final int ms = int.parse(sync.group(1)!);
      final int blockEnd = i + 1 < syncs.length
          ? syncs[i + 1].start
          : _endOfBody(source, sync.end);
      final String block = source.substring(sync.end, blockEnd);
      _readParagraphs(block, (cls, text) {
        marks.putIfAbsent(cls, () => []).add(_Mark(ms, seq++, text));
      });
    }

    final List<SubtitleTrack> tracks = [];
    for (final MapEntry<String, List<_Mark>> entry in marks.entries) {
      final List<SubtitleCue> cues = _toCues(entry.value);
      if (cues.isEmpty) continue;
      final String cls = entry.key;
      tracks.add(
        SubtitleTrack(label: classNames[cls.toUpperCase()] ?? cls, cues: cues),
      );
    }
    return tracks;
  }

  int _endOfBody(String source, int from) {
    final RegExpMatch? m = _bodyEnd.firstMatch(source.substring(from));
    return m == null ? source.length : from + m.start;
  }

  /// SYNC 하나 안의 `<P Class=..>` 문단들. P가 없으면 클래스 이름 없는 문단 하나로 본다.
  void _readParagraphs(
    String block,
    void Function(String cls, String text) add,
  ) {
    final List<RegExpMatch> ps = _p.allMatches(block).toList();
    if (ps.isEmpty) {
      add('', cleanSubtitleMarkup(block, html: true));
      return;
    }
    for (int i = 0; i < ps.length; i++) {
      final RegExpMatch p = ps[i];
      final String cls = _classAttr.firstMatch(p.group(1)!)?.group(1) ?? '';
      final int end = i + 1 < ps.length ? ps[i + 1].start : block.length;
      add(cls, cleanSubtitleMarkup(block.substring(p.end, end), html: true));
    }
  }

  /// `<STYLE>`의 `.KRCC { Name:Korean; lang:ko-KR; }`에서 보기 좋은 이름을 뽑는다.
  /// 이름(Name) → 언어 코드(lang) → 클래스 이름 순으로 쓴다.
  Map<String, String> _readClassNames(String source) {
    final Map<String, String> names = {};
    for (final RegExpMatch m in _styleRule.allMatches(source)) {
      final String cls = m.group(1)!.toUpperCase();
      final Map<String, String> props = {};
      for (final String part in m.group(2)!.split(';')) {
        final int colon = part.indexOf(':');
        if (colon < 0) continue;
        props[part.substring(0, colon).trim().toLowerCase()] = part
            .substring(colon + 1)
            .trim();
      }
      final String? label = (props['name']?.isNotEmpty ?? false)
          ? props['name']
          : props['lang'];
      if (label != null && label.isNotEmpty) names[cls] = label;
    }
    return names;
  }

  List<SubtitleCue> _toCues(List<_Mark> list) {
    // 시각 순으로. 같은 시각이 여러 번 나오면 파일에서 뒤에 나온 것만 쓴다 (엉성한 파일 대비).
    list.sort((a, b) {
      final int byTime = a.ms.compareTo(b.ms);
      return byTime != 0 ? byTime : a.seq.compareTo(b.seq);
    });
    final List<SubtitleCue> cues = [];
    for (int i = 0; i < list.length; i++) {
      final _Mark m = list[i];
      if (m.text.isEmpty) continue;
      int? endMs;
      for (int j = i + 1; j < list.length; j++) {
        if (list[j].ms > m.ms) {
          endMs = list[j].ms;
          break;
        }
      }
      // 같은 시각의 다음 표시가 있으면 이 문장은 덮인 것이므로 건너뛴다.
      if (i + 1 < list.length && list[i + 1].ms == m.ms) continue;
      final Duration start = Duration(milliseconds: m.ms);
      cues.add(
        SubtitleCue(
          start: start,
          end: endMs != null
              ? Duration(milliseconds: endMs)
              : start + lastCueLength,
          text: m.text,
        ),
      );
    }
    return cues;
  }
}

class _Mark {
  _Mark(this.ms, this.seq, this.text);
  final int ms;

  /// 파일 안에서 나온 순서 (같은 시각끼리 순서를 지키려고 — Dart 정렬은 순서를 보장하지 않음).
  final int seq;
  final String text;
}
