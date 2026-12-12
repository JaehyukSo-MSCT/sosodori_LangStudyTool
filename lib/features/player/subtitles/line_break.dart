/// 자막 줄바꿈 다듬기 (F5-9). Flutter 화면 부품을 쓰지 않는 순수 Dart — `dart test`로 시험 (D-016).
library;

/// 긴 자막이 줄을 넘길 때 **띄어쓰기 자리에서만** 넘기게 한다.
///
/// 왜: Flutter는 한글을 글자 하나하나 사이에서도 줄을 바꿔서 "읽 / 음"처럼 낱말이 쪼개진다
/// (가상 폰에서 확인, 2026-12-12). 공부용 자막은 낱말이 붙어 있어야 읽기 쉽다.
/// 낱말 안 글자 사이에 "여기서 줄 바꾸지 마" 표시(보이지 않는 글자 U+2060)를 끼운다.
/// 낱말 하나가 화면 폭보다 길면 Flutter가 알아서 그 낱말 안에서 자른다.
String keepWordsTogether(String text) {
  const String wordJoiner = '\u2060';
  return text
      .split('\n')
      .map(
        (line) => line
            .split(' ')
            .map((word) => word.runes.map(String.fromCharCode).join(wordJoiner))
            .join(' '),
      )
      .join('\n');
}
