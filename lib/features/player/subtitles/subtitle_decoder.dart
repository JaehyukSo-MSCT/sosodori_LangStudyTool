import 'dart:convert';
import 'dart:typed_data';

/// 자막 파일 바이트 → 글자 (F5-6, D-005).
///
/// 판별 순서 (ARCHITECTURE 3-3):
/// 1. 파일 맨 앞 표시(BOM)가 있으면 그대로: UTF-8 / UTF-16(LE·BE)
/// 2. 표시가 없으면 UTF-8로 **엄격하게** 읽어 본다 — 한 글자라도 틀리면 실패
/// 3. 실패하면 오래된 한국 자막 방식(EUC-KR/CP949)으로 읽는다 → [legacyKorean]
///
/// 왜 이 순서: EUC-KR 한글 바이트는 UTF-8 규칙에 거의 맞지 않아서 2번에서 확실히 걸러진다.
/// 반대로 UTF-8 파일을 EUC-KR로 먼저 읽으면 "오류 없이" 깨진 글자가 나와 버린다.
class SubtitleDecoder {
  const SubtitleDecoder({this.legacyKorean});

  /// EUC-KR/CP949 바이트를 글자로 바꾸는 함수.
  /// TODO(F5-6): 라이브러리 결정 뒤 연결 (대표 결정 대기). 없으면 UTF-8로 억지로 읽는다(깨짐 표시 �).
  final String Function(Uint8List bytes)? legacyKorean;

  String decode(Uint8List bytes) {
    if (_startsWith(bytes, const [0xEF, 0xBB, 0xBF])) {
      return utf8.decode(bytes.sublist(3), allowMalformed: true);
    }
    if (_startsWith(bytes, const [0xFF, 0xFE])) {
      return _utf16(bytes, 2, little: true);
    }
    if (_startsWith(bytes, const [0xFE, 0xFF])) {
      return _utf16(bytes, 2, little: false);
    }

    try {
      return utf8.decode(bytes);
    } on FormatException {
      final legacy = legacyKorean;
      if (legacy != null) return legacy(bytes);
      return utf8.decode(bytes, allowMalformed: true);
    }
  }

  static bool _startsWith(Uint8List bytes, List<int> prefix) {
    if (bytes.length < prefix.length) return false;
    for (int i = 0; i < prefix.length; i++) {
      if (bytes[i] != prefix[i]) return false;
    }
    return true;
  }

  static String _utf16(Uint8List bytes, int skip, {required bool little}) {
    final List<int> units = [];
    for (int i = skip; i + 1 < bytes.length; i += 2) {
      units.add(
        little
            ? bytes[i] | (bytes[i + 1] << 8)
            : (bytes[i] << 8) | bytes[i + 1],
      );
    }
    return String.fromCharCodes(units);
  }
}
