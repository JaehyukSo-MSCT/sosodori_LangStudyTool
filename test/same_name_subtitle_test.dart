import 'package:langstudytool/features/player/subtitles/same_name_subtitle.dart';
import 'package:test/test.dart';

/// 같은 이름 자막 자동 찾기 (F5-2).
void main() {
  test('영화.avi ↔ 영화.smi', () {
    expect(bestSameNameSubtitle('영화.avi', ['다른것.smi', '영화.smi']), 1);
  });

  test('대소문자·점이 여러 개인 이름도', () {
    expect(
      bestSameNameSubtitle('Friends.S01E01.mkv', ['friends.s01e01.SRT']),
      0,
    );
  });

  test('SMI와 SRT가 둘 다 있으면 SMI 먼저 (D-005)', () {
    expect(bestSameNameSubtitle('a.mp4', ['a.srt', 'a.smi', 'a.vtt']), 1);
  });

  test('자막이 아닌 파일·이름이 다른 파일은 안 고름', () {
    expect(bestSameNameSubtitle('a.mp4', ['a.mp4', 'a.jpg', 'ab.smi']), isNull);
    expect(bestSameNameSubtitle('a.mp4', []), isNull);
  });

  test('영화.ko.srt처럼 언어 표시가 붙은 것도 — 정확히 같은 이름이 먼저', () {
    expect(bestSameNameSubtitle('movie.mp4', ['movie.ko.srt']), 0);
    expect(bestSameNameSubtitle('movie.mp4', ['movie.ko.smi', 'movie.srt']), 1);
    // 언어 표시가 아닌 것(숫자 섞임)은 다른 파일로 본다
    expect(bestSameNameSubtitle('movie.mp4', ['movie.part2.srt']), isNull);
  });

  test('허락 폴더 목록: 읽기·더하기(중복 없음)', () {
    expect(subtitleFoldersFromJson(null), isEmpty);
    expect(subtitleFoldersFromJson(['a', 3, '', 'b']), ['a', 'b']);
    expect(withSubtitleFolder(['a'], 'b'), ['a', 'b']);
    expect(withSubtitleFolder(['a', 'b'], 'a'), ['a', 'b']);
  });

  test('허락 폴더 이름: 주소 → Movies/study, SD카드 표시, 빼기', () {
    expect(
      folderLabel(
        'content://com.android.externalstorage.documents/tree/primary%3AMovies%2Fstudy',
      ),
      'Movies/study',
    );
    expect(
      folderLabel(
        'content://com.android.externalstorage.documents/tree/1A2B-3C4D%3AMovies',
      ),
      'SD카드 · Movies',
    );
    expect(
      folderLabel(
        'content://com.android.externalstorage.documents/tree/primary%3A',
      ),
      '(맨 위)',
    );
    expect(withoutSubtitleFolder(['a', 'b'], 'a'), ['b']);
  });
}
