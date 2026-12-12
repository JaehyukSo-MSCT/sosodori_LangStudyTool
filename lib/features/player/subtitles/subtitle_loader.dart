import 'dart:typed_data';

import 'parsers/smi_parser.dart';
import 'parsers/srt_parser.dart';
import 'subtitle_decoder.dart';
import 'subtitle_track.dart';

/// 자막 파일 하나 → 언어별 문장 목록 (F5-4).
///
/// 형식은 **파일 안 내용**을 먼저 보고 정한다. 확장자는 틀린 경우가 있어서
/// (예: 내용은 SRT인데 이름이 `.smi`) 참고만 한다.
///
/// 지금 되는 형식: SMI · SRT · VTT. ASS·SSA·SUB·TXT는 다음 작업.
class SubtitleLoader {
  const SubtitleLoader({this.decoder = const SubtitleDecoder()});

  final SubtitleDecoder decoder;

  static final RegExp _looksSmi = RegExp(r'<sync\b', caseSensitive: false);

  /// 읽을 수 있는 문장이 없으면 빈 목록.
  List<SubtitleTrack> load(Uint8List bytes, {String fileName = ''}) {
    final String text = decoder.decode(bytes);
    return parseText(text, fileName: fileName);
  }

  List<SubtitleTrack> parseText(String text, {String fileName = ''}) {
    if (_looksSmi.hasMatch(text)) return SmiParser().parse(text);
    if (text.contains('-->')) {
      final SubtitleTrack? track = SrtParser().parse(
        text,
        label: _labelFrom(fileName),
      );
      return track == null ? const [] : [track];
    }
    return const [];
  }

  String _labelFrom(String fileName) {
    final String name = fileName.split(RegExp(r'[\\/]')).last;
    return name.isEmpty ? '자막' : name;
  }
}
