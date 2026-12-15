/// 시간 표시 규칙 (UIUX 1장, D-013)
///
/// - 0.1초 단위까지 보여 준다 — 1초 이동이 눈으로 확인돼야 하기 때문 (CLAUDE.md 7장 4번).
/// - 1시간 넘는 영상은 `01:23:45.6`, 짧은 영상은 `23:45.6` — 영상 길이에 맞춘다.
///   같은 영상 안에서는 자리 수가 바뀌지 않도록 [total](영상 전체 길이)을 기준으로 정한다.
/// - 0.1초 아래는 반올림하지 않고 버린다. 반올림하면 12.96초가 `13.0`으로 보여
///   "아직 13초에 안 왔는데 13초로 보이는" 어긋남이 생긴다.
String formatPlayTime(Duration position, {Duration? total}) {
  final bool showHours = (total ?? position) >= const Duration(hours: 1);

  // 음수 위치는 의미가 없으므로 0으로 본다 (자막 싱크 계산 중 잠깐 생길 수 있음).
  final int tenths = position.isNegative ? 0 : position.inMilliseconds ~/ 100;

  final int hours = tenths ~/ 36000;
  final int minutes = (tenths ~/ 600) % 60;
  final int seconds = (tenths ~/ 10) % 60;
  final int tenth = tenths % 10;

  String two(int n) => n.toString().padLeft(2, '0');

  final String rest = '${two(minutes)}:${two(seconds)}.$tenth';
  return showHours ? '${two(hours)}:$rest' : rest;
}

/// 사람이 적은 시간 → 값 (구간 반복 시간 입력, F7-3). 못 읽으면 null.
///
/// 받는 것:
/// - `01:12:03.5` · `12:03.5` · `12:03` · `75.5`(초만) — `:`로 나눈 시·분·초, 초에 소수점
/// - **숫자만** `0120035` — 폰 숫자 자판에 `:`가 없을 때를 위해, 끝에서부터
///   0.1초 1자리 · 초 2자리 · 분 2자리 · 나머지 시로 읽는다 (UIUX 1장 "`:`와 `.`는 저절로 채움").
///   예: `12035` → `12:03.5`, `112035` → `01:12:03.5`, `35` → `3.5초`.
///
/// 분·초는 60 미만이어야 한다 (`12:75`는 틀림). 결과는 0.1초 단위로 버린다.
Duration? parsePlayTime(String input) {
  final String s = input.trim().replaceAll(',', '.').replaceAll(' ', '');
  if (s.isEmpty) return null;

  int hours = 0;
  int minutes = 0;
  double seconds;

  if (RegExp(r'^\d+$').hasMatch(s) && s.length >= 2) {
    // 숫자만: 끝 1자리 = 0.1초, 그 앞 2자리 = 초, 그 앞 2자리 = 분, 나머지 = 시.
    final String digits = s.padLeft(7, '0');
    final int n = digits.length;
    final int tenth = int.parse(digits.substring(n - 1));
    final int sec = int.parse(digits.substring(n - 3, n - 1));
    minutes = int.parse(digits.substring(n - 5, n - 3));
    hours = int.parse(digits.substring(0, n - 5));
    seconds = sec + tenth / 10;
    if (sec >= 60 || minutes >= 60) return null;
  } else {
    final List<String> parts = s.split(':');
    if (parts.length > 3) return null;
    final String secText = parts.last;
    if (!RegExp(r'^(\d+(\.\d*)?|\.\d+)$').hasMatch(secText)) return null;
    seconds = double.parse(secText);
    final List<int> rest = [];
    for (final String p in parts.sublist(0, parts.length - 1)) {
      if (!RegExp(r'^\d+$').hasMatch(p)) return null;
      rest.add(int.parse(p));
    }
    if (rest.length == 2) {
      hours = rest[0];
      minutes = rest[1];
    } else if (rest.length == 1) {
      minutes = rest[0];
    }
    // `:`가 있으면 초·분은 60 미만. 초만 적었으면(`75.5`) 그대로 받는다.
    if (parts.length > 1 && seconds >= 60) return null;
    if (parts.length > 2 && minutes >= 60) return null;
  }

  final int ms = ((hours * 3600 + minutes * 60) * 1000 + seconds * 1000)
      .round();
  return Duration(milliseconds: (ms ~/ 100) * 100);
}
