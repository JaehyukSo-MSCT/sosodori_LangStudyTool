import 'package:langstudytool/features/player/open_failure.dart';
import 'package:test/test.dart';

/// 열 수 없는 파일 안내 (F2-5).
void main() {
  test('파일을 못 읽으면 "찾을 수 없음" — 엔진 오류든 시간 초과든', () {
    expect(
      OpenFailure.classify(engineError: true, readable: false),
      OpenFailure.notFound,
    );
    expect(
      OpenFailure.classify(engineError: false, readable: false),
      OpenFailure.notFound,
    );
  });

  test('파일은 읽히는데 엔진이 못 열면 "형식"', () {
    expect(
      OpenFailure.classify(engineError: true, readable: true),
      OpenFailure.unsupported,
    );
    expect(OpenFailure.unsupported.title, '이 파일 형식은 열 수 없습니다');
  });

  test('오류 없이 오래 걸리면 "너무 오래"', () {
    expect(
      OpenFailure.classify(engineError: false, readable: true),
      OpenFailure.tooSlow,
    );
  });

  test('형식이 안 맞는 파일만 최근 목록에서 뺀다 (못 찾은 파일은 흐린 카드로 남김)', () {
    expect(OpenFailure.unsupported.removeFromRecent, isTrue);
    expect(OpenFailure.notFound.removeFromRecent, isFalse);
    expect(OpenFailure.tooSlow.removeFromRecent, isFalse);
  });
}
