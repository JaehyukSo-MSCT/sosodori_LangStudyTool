import 'package:langstudytool/features/player/subtitles/embedded_subtitle.dart';
import 'package:test/test.dart';

/// 영상 안 자막 (MKV) — 이름 붙이기와 처음 고를 트랙.
void main() {
  test('이름: 언어 코드 → 한국어/English, 이름이 있으면 함께', () {
    expect(const EmbeddedSubtitle(id: '1', language: 'kor').label(0), '한국어');
    expect(
      const EmbeddedSubtitle(id: '2', language: 'eng', title: 'SDH').label(1),
      'English (SDH)',
    );
    // 이름에 이미 언어가 들어 있으면 겹치지 않게
    expect(
      const EmbeddedSubtitle(
        id: '2',
        language: 'eng',
        title: 'English',
      ).label(1),
      'English',
    );
    expect(
      const EmbeddedSubtitle(
        id: '2',
        language: 'kor',
        title: 'Korean Full',
      ).label(1),
      'Korean Full',
    );
    expect(const EmbeddedSubtitle(id: '3', title: '감독 해설').label(2), '감독 해설');
    expect(const EmbeddedSubtitle(id: '4', language: 'tha').label(3), 'THA');
    expect(const EmbeddedSubtitle(id: '5').label(4), '자막 5');
  });

  test('처음 고를 트랙: 저장한 것 → 기본 표시 → 첫 번째', () {
    const List<EmbeddedSubtitle> t = [
      EmbeddedSubtitle(id: '1', language: 'eng'),
      EmbeddedSubtitle(id: '2', language: 'kor', isDefault: true),
      EmbeddedSubtitle(id: '3', language: 'jpn'),
    ];
    expect(pickEmbedded(t), 1);
    expect(pickEmbedded(t, savedId: '3'), 2);
    expect(pickEmbedded(t, savedId: '9'), 1); // 저장한 트랙이 없어졌으면 기본
    expect(pickEmbedded(t.sublist(0, 1)), 0);
    expect(pickEmbedded(const []), isNull);
  });
}
