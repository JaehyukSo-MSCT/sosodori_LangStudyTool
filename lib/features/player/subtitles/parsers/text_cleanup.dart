/// 자막 글자 다듬기 — 형식마다 섞여 있는 꾸밈 태그를 빼고 보여 줄 글자만 남긴다.
///
/// 꾸밈(색·굵게·기울임·위치)은 단순화한다 (ARCHITECTURE 3-3): 공부에는 글자가 중요하고,
/// 꾸밈을 다 살리려면 형식마다 그리기 규칙이 따로 필요해서.
library;

final RegExp _br = RegExp(r'<br\s*/?>', caseSensitive: false);
final RegExp _tag = RegExp(r'<[^>]*>');
final RegExp _assOverride = RegExp(r'\{\\[^}]*\}');
final RegExp _spaces = RegExp(r'[ \t ]+');
final RegExp _numericEntity = RegExp(r'&#(x?)([0-9a-fA-F]+);');

const Map<String, String> _entities = {
  '&nbsp;': ' ',
  '&amp;': '&',
  '&lt;': '<',
  '&gt;': '>',
  '&quot;': '"',
  '&apos;': "'",
};

/// [raw]에서 태그를 빼고 줄을 정리한다.
///
/// [html]이 true(SMI)면 원본의 줄바꿈은 그냥 띄어쓰기이고, `<br>`만 줄바꿈이다 (HTML 규칙).
/// false(SRT·VTT)면 원본 줄바꿈이 그대로 줄바꿈이다.
String cleanSubtitleMarkup(String raw, {required bool html}) {
  String s = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  if (html) s = s.replaceAll('\n', ' ');
  s = s.replaceAll(_br, '\n');
  s = s.replaceAll(_tag, '');
  s = s.replaceAll(_assOverride, '');
  s = _decodeEntities(s);
  final List<String> lines = s
      .split('\n')
      .map((line) => line.replaceAll(_spaces, ' ').trim())
      .where((line) => line.isNotEmpty)
      .toList();
  return lines.join('\n');
}

String _decodeEntities(String s) {
  String out = s;
  _entities.forEach((k, v) {
    out = out.replaceAll(RegExp(RegExp.escape(k), caseSensitive: false), v);
  });
  return out.replaceAllMapped(_numericEntity, (m) {
    final int? code = int.tryParse(
      m.group(2)!,
      radix: m.group(1)!.isEmpty ? 10 : 16,
    );
    if (code == null || code <= 0 || code > 0x10FFFF) return m.group(0)!;
    return String.fromCharCode(code);
  });
}
