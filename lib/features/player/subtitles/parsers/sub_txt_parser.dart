import '../subtitle_track.dart';
import 'text_cleanup.dart';

/// SUB · TXT 자막 읽기 (F5-4, D-005).
///
/// `.sub`·`.txt`는 확장자만 같고 속 모양이 여러 가지라, 내용을 보고 셋 중 하나로 읽는다.
///
/// 1. **MicroDVD** (`.sub`·`.txt`): 시각이 아니라 **장면 번호(프레임)**로 적는다.
///    ```
///    {1}{1}23.976              ← (있으면) 이 파일의 초당 장면 수
///    {24}{72}안녕|두 번째 줄     ← 24번째 장면부터 72번째 장면까지, | = 줄바꿈
///    ```
///    초당 장면 수를 모르면 시각이 틀리므로 [fps]로 받는다. 파일 첫 줄에 적혀 있으면 그걸 쓴다.
/// 2. **SubViewer** (`.sub`): `00:00:01.00,00:00:03.50` 다음 줄에 글자, `[br]` = 줄바꿈.
/// 3. **TMPlayer** (`.txt`): `00:00:01:안녕` 또는 `0:00:01=안녕`. 끝 시각이 없어서
///    **다음 문장 시작까지**(최대 [_tmplayerMaxLength]) 보여 준다. `|` = 줄바꿈.
///
/// (영상 그림으로 된 VobSub `.sub`+`.idx`는 글자가 아니라 그림이라 여기서 못 읽는다 — 영상 안 자막과 함께 나중에.)
class SubTxtParser {
  /// MicroDVD 기본 초당 장면 수. 영화 대부분이 23.976이라 이 값을 기본으로 한다.
  /// TODO(F5): 영상을 열면 그 영상의 실제 값(mpv `container-fps`)을 넘겨 준다.
  static const double defaultFps = 23.976;

  static const Duration _tmplayerMaxLength = Duration(seconds: 5);

  static final RegExp _microDvd = RegExp(r'^\{(\d+)\}\{(\d*)\}(.*)$');
  static final RegExp _microDvdStyle = RegExp(r'\{[a-zA-Z]:[^}]*\}');
  static final RegExp _subViewerTime = RegExp(
    r'^(\d{1,2}):(\d{2}):(\d{2})\.(\d{1,3})\s*,\s*(\d{1,2}):(\d{2}):(\d{2})\.(\d{1,3})\s*$',
  );
  static final RegExp _tmplayer = RegExp(
    r'^(\d{1,2}):(\d{2}):(\d{2})[:=](.*)$',
  );

  /// 이 내용이 셋 중 하나로 보이는지 (형식 고르기용).
  static bool looksLike(String text) {
    for (final String raw in text.split('\n').take(50)) {
      final String line = raw.trim();
      if (_microDvd.hasMatch(line) ||
          _subViewerTime.hasMatch(line) ||
          _tmplayer.hasMatch(line)) {
        return true;
      }
    }
    return false;
  }

  /// 문장이 없으면 null.
  SubtitleTrack? parse(
    String source, {
    String label = '',
    double fps = defaultFps,
  }) {
    final List<String> lines = source
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceFirst('﻿', '')
        .split('\n')
        .map((l) => l.trim())
        .toList();

    final List<SubtitleCue> cues;
    if (lines.any(_microDvd.hasMatch)) {
      cues = _parseMicroDvd(lines, fps);
    } else if (lines.any(_subViewerTime.hasMatch)) {
      cues = _parseSubViewer(lines);
    } else {
      cues = _parseTmplayer(lines);
    }
    if (cues.isEmpty) return null;
    return SubtitleTrack(label: label, cues: cues);
  }

  List<SubtitleCue> _parseMicroDvd(List<String> lines, double fps) {
    double rate = fps;
    final List<SubtitleCue> cues = [];
    for (final String line in lines) {
      final RegExpMatch? m = _microDvd.firstMatch(line);
      if (m == null) continue;
      final int from = int.parse(m.group(1)!);
      final int? to = int.tryParse(m.group(2)!);
      final String body = m.group(3)!;

      // {1}{1}23.976 — 파일이 알려 주는 초당 장면 수.
      final double? declared = double.tryParse(body.trim());
      if (from <= 1 && (to ?? 0) <= 1 && declared != null && declared > 0) {
        rate = declared;
        continue;
      }
      if (to == null || to <= from) continue;

      final String text = _clean(
        body.replaceAll(_microDvdStyle, '').split('|').map(_dropItalicSlash),
      );
      if (text.isEmpty) continue;
      cues.add(
        SubtitleCue(
          start: _frames(from, rate),
          end: _frames(to, rate),
          text: text,
        ),
      );
    }
    return cues;
  }

  List<SubtitleCue> _parseSubViewer(List<String> lines) {
    final List<SubtitleCue> cues = [];
    for (int i = 0; i < lines.length; i++) {
      final RegExpMatch? m = _subViewerTime.firstMatch(lines[i]);
      if (m == null) continue;
      // 다음 빈 줄(또는 다음 시각 줄)까지가 글자.
      final List<String> body = [];
      int j = i + 1;
      while (j < lines.length &&
          lines[j].isNotEmpty &&
          !_subViewerTime.hasMatch(lines[j])) {
        body.addAll(lines[j].split(RegExp(r'\[br\]', caseSensitive: false)));
        j++;
      }
      final Duration start = _hms(m, 1);
      final Duration end = _hms(m, 5);
      final String text = _clean(body);
      if (text.isNotEmpty && end > start) {
        cues.add(SubtitleCue(start: start, end: end, text: text));
      }
      i = j - 1;
    }
    return cues;
  }

  List<SubtitleCue> _parseTmplayer(List<String> lines) {
    final List<({Duration at, String text})> marks = [];
    for (final String line in lines) {
      final RegExpMatch? m = _tmplayer.firstMatch(line);
      if (m == null) continue;
      marks.add((
        at: Duration(
          hours: int.parse(m.group(1)!),
          minutes: int.parse(m.group(2)!),
          seconds: int.parse(m.group(3)!),
        ),
        text: _clean(m.group(4)!.split('|')),
      ));
    }
    marks.sort((a, b) => a.at.compareTo(b.at));

    final List<SubtitleCue> cues = [];
    for (int i = 0; i < marks.length; i++) {
      // 빈 글자 줄 = 앞 문장 끝 표시라 그 자체는 문장이 아니다.
      if (marks[i].text.isEmpty) continue;
      final Duration start = marks[i].at;
      Duration end = start + _tmplayerMaxLength;
      if (i + 1 < marks.length && marks[i + 1].at < end) {
        end = marks[i + 1].at;
      }
      if (end <= start) continue;
      cues.add(SubtitleCue(start: start, end: end, text: marks[i].text));
    }
    return cues;
  }

  static String _clean(Iterable<String> lines) =>
      cleanSubtitleMarkup(lines.join('\n'), html: false);

  /// MicroDVD에서 줄 맨 앞 `/`는 기울임 표시라 뺀다.
  static String _dropItalicSlash(String line) =>
      line.startsWith('/') ? line.substring(1) : line;

  static Duration _frames(int frame, double fps) =>
      Duration(microseconds: (frame / fps * 1000000).round());

  static Duration _hms(RegExpMatch m, int first) {
    final String frac = m.group(first + 3)!;
    final int ms = frac.length == 3
        ? int.parse(frac)
        : int.parse(frac.padRight(2, '0')) * 10;
    return Duration(
      hours: int.parse(m.group(first)!),
      minutes: int.parse(m.group(first + 1)!),
      seconds: int.parse(m.group(first + 2)!),
      milliseconds: ms,
    );
  }
}
