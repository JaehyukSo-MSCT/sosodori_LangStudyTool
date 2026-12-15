/// 재생 속도 규칙 (F8, D-006·D-013).
///
/// 순수 Dart — 순서·표시·저장 값 다듬기를 `dart test`로 시험하려고 화면과 떼어 놓았다 (D-016).
library;

/// 고를 수 있는 속도. 요구사항(R8)이 정한 다섯 가지뿐이다 (D-006).
const List<double> kPlaybackSpeeds = [1.0, 1.5, 2.0, 2.5, 3.0];

/// [속도] 버튼 한 번 = 다음 속도. 3배 다음은 1배로 돌아간다 (D-013).
/// 목록에 없는 값이면(저장 값이 이상할 때) 1배.
double nextSpeed(double current) {
  final int i = kPlaybackSpeeds.indexOf(current);
  if (i < 0) return kPlaybackSpeeds.first;
  return kPlaybackSpeeds[(i + 1) % kPlaybackSpeeds.length];
}

/// 화면 표시: `1배` · `1.5배` · `2배`. 정수면 소수점을 뺀다.
String formatSpeed(double speed) {
  final String number = speed == speed.roundToDouble()
      ? speed.toInt().toString()
      : speed.toString();
  return '$number배';
}

/// 저장해 둔 값을 읽을 때: 다섯 속도 중 하나가 아니면 1배.
/// (앱을 고치다 속도 목록이 바뀌어도 이상한 속도로 재생되지 않게.)
double speedFromJson(Object? value) {
  if (value is num && kPlaybackSpeeds.contains(value.toDouble())) {
    return value.toDouble();
  }
  return kPlaybackSpeeds.first;
}
