import 'dart:convert';
import 'dart:typed_data';

import 'package:cp949_codec/cp949_codec.dart';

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
  const SubtitleDecoder({
    this.legacyKorean = decodeCp949,
    this.encoding = SubtitleEncoding.auto,
  });

  /// 설정 화면의 "글자 인코딩" (S3). 자동이 아니면 2·3번 판별을 건너뛰고 그 방식으로 읽는다 —
  /// 자동 판별이 틀려 글자가 깨질 때 손으로 고치는 길. 파일 맨 앞 표시(BOM)는 늘 따른다.
  final SubtitleEncoding encoding;

  /// EUC-KR/CP949 바이트를 글자로 바꾸는 함수. 기본은 [decodeCp949] (D-017).
  /// 시험에서 바꿔 끼울 수 있게 밖에서 넣을 수 있다. null이면 UTF-8로 억지로 읽는다(깨짐 표시 �).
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

    switch (encoding) {
      case SubtitleEncoding.utf8:
        return utf8.decode(bytes, allowMalformed: true);
      case SubtitleEncoding.cp949:
        return (legacyKorean ?? decodeCp949)(bytes);
      case SubtitleEncoding.auto:
        break;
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

/// 오래된 한국 자막(EUC-KR/CP949) 바이트 → 글자 (D-017, `cp949_codec`).
///
/// CP949는 EUC-KR에 "똠"·"햏" 같은 한글 8,822자를 더한 방식이라 EUC-KR 파일도 그대로 읽힌다.
/// 틀린 바이트가 섞여 있어도(손상된 파일) 앱이 멈추지 않게 그 자리만 �로 보여 준다.
String decodeCp949(Uint8List bytes) =>
    const CP949Codec(allowInvalid: true).decode(bytes);

/// 자막 글자 인코딩 고르기 (설정 화면 S3). 기본은 자동.
enum SubtitleEncoding {
  auto('자동'),
  cp949('EUC-KR'),
  utf8('UTF-8');

  const SubtitleEncoding(this.label);

  final String label;
}
