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
  final int tenths =
      position.isNegative ? 0 : position.inMilliseconds ~/ 100;

  final int hours = tenths ~/ 36000;
  final int minutes = (tenths ~/ 600) % 60;
  final int seconds = (tenths ~/ 10) % 60;
  final int tenth = tenths % 10;

  String two(int n) => n.toString().padLeft(2, '0');

  final String rest = '${two(minutes)}:${two(seconds)}.$tenth';
  return showHours ? '${two(hours)}:$rest' : rest;
}
