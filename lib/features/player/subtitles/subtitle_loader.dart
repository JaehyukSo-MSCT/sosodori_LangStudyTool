import 'dart:typed_data';

import 'parsers/ass_parser.dart';
import 'parsers/smi_parser.dart';
import 'parsers/srt_parser.dart';
import 'parsers/sub_txt_parser.dart';
import 'subtitle_decoder.dart';
import 'subtitle_track.dart';

/// 자막 파일 하나 → 언어별 문장 목록 (F5-4).
///
/// 형식은 **파일 안 내용**을 먼저 보고 정한다. 확장자는 틀린 경우가 있어서
/// (예: 내용은 SRT인데 이름이 `.smi`) 참고만 한다.
///
/// 되는 형식: SMI · SRT · VTT · ASS · SSA · SUB(MicroDVD·SubViewer) · TXT(TMPlayer·MicroDVD).
/// 확인 순서가 중요하다: 더 분명한 표시가 있는 형식부터 본다 (SMI `<SYNC` → ASS `[Events]`
/// → SRT/VTT `-->` → 나머지). 예: ASS 글자 안에 `-->`가 있어도 ASS로 읽힌다.
class SubtitleLoader {
  const SubtitleLoader({this.decoder = const SubtitleDecoder()});

  final SubtitleDecoder decoder;

  static final RegExp _looksSmi = RegExp(r'<sync\b', caseSensitive: false);
  static final RegExp _looksAss = RegExp(
    r'^\s*(\[events\]|dialogue:)',
    caseSensitive: false,
    multiLine: true,
  );

  /// 읽을 수 있는 문장이 없으면 빈 목록.
  ///
  /// [fps]: 장면 번호로 적힌 자막(MicroDVD)을 시각으로 바꿀 때 쓰는 영상의 초당 장면 수.
  List<SubtitleTrack> load(
    Uint8List bytes, {
    String fileName = '',
    double fps = SubTxtParser.defaultFps,
  }) {
    final String text = decoder.decode(bytes);
    return parseText(text, fileName: fileName, fps: fps);
  }

  List<SubtitleTrack> parseText(
    String text, {
    String fileName = '',
    double fps = SubTxtParser.defaultFps,
  }) {
    if (_looksSmi.hasMatch(text)) return SmiParser().parse(text);

    final String label = _labelFrom(fileName);
    final SubtitleTrack? track;
    if (_looksAss.hasMatch(text)) {
      track = AssParser().parse(text, label: label);
    } else if (text.contains('-->')) {
      track = SrtParser().parse(text, label: label);
    } else if (SubTxtParser.looksLike(text)) {
      track = SubTxtParser().parse(text, label: label, fps: fps);
    } else {
      track = null;
    }
    return track == null ? const [] : [track];
  }

  String _labelFrom(String fileName) {
    final String name = fileName.split(RegExp(r'[\\/]')).last;
    return name.isEmpty ? '자막' : name;
  }
}
