/// 영상을 못 열었을 때 그 이유를 쉬운 말로 (F2-5).
///
/// 재생 엔진(mpv)의 오류 글은 영어·기술 용어라 그대로 보여 주지 않는다. 대신
/// "파일을 아직 읽을 수 있는가"를 한 번 더 확인해서 이유를 나눈다 —
/// 오류 글의 문구로 나누면 엔진 버전이 바뀔 때 틀어지기 쉬워서.
enum OpenFailure {
  /// 파일이 지워졌거나 옮겨졌거나, 읽기 권한이 사라짐.
  notFound('파일을 찾을 수 없습니다', '지워졌거나 다른 곳으로 옮겨졌습니다.'),

  /// 파일은 있는데 엔진이 못 읽음 — 지원하지 않는 형식, 망가진 파일, 영상이 아닌 파일.
  unsupported('이 파일 형식은 열 수 없습니다', '영상 파일이 아니거나 파일이 망가졌습니다.'),

  /// 열리지도 실패하지도 않고 오래 걸림.
  tooSlow('영상을 여는 데 너무 오래 걸립니다', '잠시 뒤 다시 열어 보세요.');

  const OpenFailure(this.title, this.detail);

  /// 큰 글자 한 줄.
  final String title;

  /// 작은 글자 설명.
  final String detail;

  /// [engineError]: 엔진이 오류를 냈는가 (아니면 시간 초과).
  /// [readable]: 실패한 뒤 파일을 다시 열어 봤을 때 읽혔는가.
  static OpenFailure classify({
    required bool engineError,
    required bool readable,
  }) {
    if (!readable) return notFound;
    return engineError ? unsupported : tooSlow;
  }

  /// 최근 목록에서 뺄지. 형식이 안 맞는 파일은 다시 눌러도 못 여니 목록만 차지한다.
  /// 못 찾은 파일은 남긴다 — 홈에서 흐린 카드로 "파일을 찾을 수 없습니다"를 보여 주는 게 규칙 (S1).
  bool get removeFromRecent => this == unsupported;
}
