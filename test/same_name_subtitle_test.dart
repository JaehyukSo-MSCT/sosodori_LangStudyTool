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

  test('이름이 달라도 제목+연도가 같으면 (D-022) — 정확히 같은 이름이 먼저', () {
    const String video = 'The Intern 2015.1080p.WEB-DL.x264.AC3.mkv';
    expect(movieTitleKey(video), 'the intern 2015');
    expect(
      bestSameNameSubtitle(video, [
        'The.Nanny.Diaries.2007.720p.smi',
        'The.Intern.2015.HDRip.XviD.AC3-EVO.srt',
      ]),
      1,
    );
    // 정확히 같은 이름이 있으면 그쪽
    expect(
      bestSameNameSubtitle(video, [
        'The.Intern.2015.HDRip.smi',
        'The Intern 2015.1080p.WEB-DL.x264.AC3.srt',
      ]),
      1,
    );
    // 제목이 같아도 연도가 다르면 다른 영화
    expect(bestSameNameSubtitle('Dune.2021.mkv', ['Dune.1984.smi']), isNull);
  });

  test('제목 열쇠: 회차·첫 낱말 연도·표시 없음', () {
    expect(movieTitleKey('Friends.S01E01.720p.mkv'), 'friends s01e01');
    expect(movieTitleKey('Show (2019) S01E02 [1080p].mkv'), 'show 2019 s01e02');
    expect(movieTitleKey('2012.2009.BluRay.mkv'), '2012 2009');
    expect(movieTitleKey('2012.mkv'), isNull);
    expect(movieTitleKey('Home.Video.mp4'), isNull);
    // 연도 없는 이름끼리는 제목이 같아도 고르지 않음 (엉뚱한 자막 방지)
    expect(
      bestSameNameSubtitle('Movie.HDRip.mkv', ['Movie.WEB-DL.smi']),
      isNull,
    );
    expect(
      bestSameNameSubtitle('Friends.S01E01.mkv', ['Friends.S01E02.smi']),
      isNull,
    );
  });
}
