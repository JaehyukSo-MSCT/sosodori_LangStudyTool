// 시험용 자막이 실제 읽기 길(CP949 바이트 → 글자 판별 → SMI)을 거쳐 제 시간에 나오는지 (F5).
// D-016: flutter_test 대신 package:test.
import 'package:test/test.dart';

import 'package:langstudytool/features/player/subtitles/sample_subtitle.dart';

void main() {
  test('시험용 자막: 한국어 먼저, 제 시간에 나오고 사라진다, 드문 한글도 그대로', () {
    final tracks = loadSampleSubtitles();
    expect(tracks.map((t) => t.label), ['Korean', 'English']);
    final track = tracks.first;
    expect(track.textAt(const Duration(milliseconds: 900)), isNull);
    expect(
      track.textAt(const Duration(milliseconds: 1000)),
      '시험 자막 하나 - 1.0초에 나옴',
    );
    expect(track.textAt(const Duration(milliseconds: 4500)), isNull);
    expect(
      track.textAt(const Duration(milliseconds: 5000)),
      '둘 - 5.0초\n두 줄 자막도 가운데로',
    );
    expect(track.textAt(const Duration(seconds: 21)), endsWith('똠'));
    expect(track.textAt(const Duration(seconds: 50)), isNull);
    expect(
      tracks[1].textAt(const Duration(seconds: 2)),
      'Test subtitle one - 1.0s',
    );
  });
}
