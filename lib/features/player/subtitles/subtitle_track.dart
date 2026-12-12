/// 자막 문장 목록 (D-012, TERMS "자막 문장 목록").
///
/// 앱이 자막을 직접 읽고 그리기 때문에(D-012), 어떤 형식(SMI·SRT·VTT …)이든
/// 읽고 나면 모두 이 모양 하나로 바꾼다. 화면은 형식을 몰라도 된다.
/// 이 목록이 있어야 나중 후보 기능(이전/다음 문장, 한 문장 반복, 두 언어 동시)도 얹을 수 있다.
library;

/// 자막 한 문장: 언제부터 언제까지 어떤 글자를 보여 줄지.
class SubtitleCue {
  const SubtitleCue({
    required this.start,
    required this.end,
    required this.text,
  });

  final Duration start;
  final Duration end;

  /// 보여 줄 글자. 줄바꿈은 `\n`. 꾸밈 태그(색·굵게 등)는 이미 빠진 상태.
  final String text;

  @override
  String toString() => 'SubtitleCue($start ~ $end: $text)';
}

/// 한 언어(또는 한 파일)의 자막 문장 목록.
class SubtitleTrack {
  SubtitleTrack({required this.label, required List<SubtitleCue> cues})
    : cues = List.unmodifiable(
        [...cues]..sort((a, b) => a.start.compareTo(b.start)),
      );

  /// 언어 고르기 화면에 보일 이름 (예: `Korean`, `English`, SMI 클래스 이름).
  final String label;

  /// 시작 시각 순으로 정렬된 문장들.
  final List<SubtitleCue> cues;

  /// [position]에 보여야 할 글자. 없으면 null.
  ///
  /// 자막 싱크(F6, D-012)는 여기서 처리한다: `재생 위치 − 싱크 값`으로 문장을 찾는다.
  /// 싱크 +1.2초(자막 늦게) → 1.2초 전 위치의 문장을 지금 보여 준다.
  /// 문장 목록 자체는 고치지 않는다 — 싱크를 바꿔도 다시 읽을 필요가 없게.
  String? textAt(Duration position, {Duration offset = Duration.zero}) {
    final Duration p = position - offset;
    final int last = _lastStartingAtOrBefore(p);
    if (last < 0) return null;

    // 문장이 겹치는 자막도 있어서(두 사람이 동시에 말할 때) 바로 앞 몇 개까지 본다.
    final List<String> active = [];
    for (int i = last; i >= 0 && i > last - _overlapLookBack; i--) {
      final SubtitleCue cue = cues[i];
      if (p < cue.end) active.add(cue.text);
    }
    if (active.isEmpty) return null;
    return active.reversed.join('\n');
  }

  static const int _overlapLookBack = 5;

  /// 시작 시각이 [p] 이하인 마지막 문장의 번호 (이진 탐색 — 긴 영화 자막도 빠르게).
  int _lastStartingAtOrBefore(Duration p) {
    int lo = 0;
    int hi = cues.length - 1;
    int found = -1;
    while (lo <= hi) {
      final int mid = (lo + hi) >> 1;
      if (cues[mid].start <= p) {
        found = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return found;
  }
}
