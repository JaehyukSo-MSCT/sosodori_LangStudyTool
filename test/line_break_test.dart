// 자막 줄바꿈: 낱말 안에서는 줄이 안 바뀌게 (F5-9). D-016: package:test.
import 'package:test/test.dart';

import 'package:langstudytool/features/player/subtitles/line_break.dart';

void main() {
  test('낱말 안 글자 사이에만 보이지 않는 표시가 들어가고, 띄어쓰기·줄바꿈은 그대로', () {
    const String j = '\u2060';
    expect(keepWordsTogether('읽음 똠'), '읽$j음 똠');
    expect(keepWordsTogether('ab\ncd'), 'a${j}b\nc${j}d');
    expect(keepWordsTogether('가'), '가');
  });

  test('표시를 빼면 원래 글자와 같다', () {
    const String s = '다섯 - 30.0초. 아주 긴 문장\nTwo lines';
    expect(keepWordsTogether(s).replaceAll('\u2060', ''), s);
  });
}
