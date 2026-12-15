import 'package:material_ui/material_ui.dart';

import 'line_break.dart';
import 'subtitle_settings.dart';
import 'subtitle_track.dart';

/// 영상 위에 자막을 그리는 부품 (F5-9, D-012).
///
/// - 재생 위치가 바뀔 때마다 [track]에서 지금 문장을 찾아 그린다.
/// - 자막 싱크([offset], F6)는 문장 목록을 고치지 않고 찾을 때만 적용한다 (D-012).
/// - 흰 글자 + 검은 테두리 (UIUX 8장) — 밝은 장면·어두운 장면 모두 읽히게.
/// - 손가락 입력은 받지 않는다(IgnorePointer) — 자막 위를 두 번 톡톡해도 정확 이동이 되게 (D-008).
/// - 자리는 이 부품을 놓는 쪽(재생 화면)이 정한다: 영상 칸 맨 아래, 조작 버튼과 겹치지 않게 (F5-9).
class SubtitleLayer extends StatelessWidget {
  const SubtitleLayer({
    super.key,
    required this.track,
    required this.positionStream,
    required this.initialPosition,
    this.offset = Duration.zero,
    this.size = SubtitleSize.normal,
  });

  final SubtitleTrack track;
  final Stream<Duration> positionStream;
  final Duration initialPosition;
  final Duration offset;
  final SubtitleSize size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: StreamBuilder<Duration>(
        stream: positionStream,
        initialData: initialPosition,
        builder: (context, snapshot) {
          final String? text = track.textAt(
            snapshot.data ?? Duration.zero,
            offset: offset,
          );
          if (text == null || text.isEmpty) return const SizedBox.shrink();
          return _OutlinedText(
            text: keepWordsTogether(text),
            fontSize: size.fontSize,
          );
        },
      ),
    );
  }
}

/// 영상 안 자막(MKV 등)을 그리는 부품 (D-005·D-012).
///
/// 엔진(mpv)이 **지금 보일 글자**를 주면 [SubtitleLayer]와 같은 모양(흰 글자·검은 테두리·크기)으로 그린다.
/// 싱크는 엔진의 `sub-delay`가 맞추므로 여기서는 하지 않는다 (PlayerService.setSubtitleDelay).
class EngineSubtitleLayer extends StatelessWidget {
  const EngineSubtitleLayer({
    super.key,
    required this.textStream,
    required this.initialText,
    this.size = SubtitleSize.normal,
  });

  final Stream<String> textStream;
  final String initialText;
  final SubtitleSize size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: StreamBuilder<String>(
        stream: textStream,
        initialData: initialText,
        builder: (context, snapshot) {
          final String text = snapshot.data ?? '';
          if (text.isEmpty) return const SizedBox.shrink();
          return _OutlinedText(
            text: keepWordsTogether(text),
            fontSize: size.fontSize,
          );
        },
      ),
    );
  }
}

/// 테두리 글자: 같은 글자를 두 번 겹쳐 그린다 — 아래는 굵은 검은 선, 위는 흰 글자.
/// (그림자만 쓰면 흰 배경 장면에서 테두리가 흐려서 선으로 그린다.)
class _OutlinedText extends StatelessWidget {
  const _OutlinedText({required this.text, required this.fontSize});

  final String text;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final TextStyle base = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w600,
      height: 1.25,
    );
    return Stack(
      children: [
        Text(
          text,
          textAlign: TextAlign.center,
          style: base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = fontSize / 5
              ..strokeJoin = StrokeJoin.round
              ..color = Colors.black,
          ),
        ),
        Text(
          text,
          textAlign: TextAlign.center,
          style: base.copyWith(color: Colors.white),
        ),
      ],
    );
  }
}
