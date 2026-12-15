import 'package:flutter/services.dart';

/// 버튼을 누를 때 아주 짧은 진동 (UIUX 2장 "누름 반응", D-013).
///
/// 설정 화면(S3)에서 끌 수 있어서, 모든 버튼은 `HapticFeedback`을 직접 부르지 않고 여기를 거친다.
/// 켜짐/꺼짐은 앱이 켜질 때(main)와 설정을 바꿀 때 [enabled]에 넣는다.
abstract final class Haptics {
  static bool enabled = true;

  static void tap() {
    if (enabled) HapticFeedback.lightImpact();
  }
}
