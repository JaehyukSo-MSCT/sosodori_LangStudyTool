import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:flutter/services.dart';

import '../../common/time_format.dart';
import '../../services/player_service.dart';
import 'subtitles/sample_subtitle.dart';
import 'subtitles/subtitle_track.dart';
import 'subtitles/subtitle_layer.dart';

/// F1 뼈대용 시험 영상.
///
/// 영상 열기(F2)가 생기기 전까지 쓰는 **임시** 주소다. 저작권 문제가 없는
/// 공개 영상(Sintel 예고편 52초, Blender Foundation, CC BY 3.0)을 인터넷에서 바로 재생한다.
/// 영상 파일을 저장소에 넣지 않기 위해 주소로 연다 (CLAUDE.md 4장).
/// 처음 쓴 구글 예제 주소는 2026-12 기준 403(접근 거부)이라 Blender 공식 주소로 바꿨다.
/// F2에서 폰 저장소의 영상을 고르게 되면 이 상수는 지운다.
const String kF1SampleVideoUrl =
    'https://download.blender.org/durian/trailer/sintel_trailer-480p.mp4';

/// S2 재생 화면 (F1 뼈대 + F4 정확 이동).
/// 영상 + 재생/일시정지 + 0.1초 시간 표시 + 되감기·앞으로 + 이동 간격 고르기 + 두 번 톡톡.
/// 나머지 아래 줄 버튼(A-B·속도·자막)과 버튼 숨기기는 F3·F5~F8에서 SCREENS.md S2대로 채운다.
class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.uri});

  final String uri;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  final PlayerService _service = PlayerService();

  /// 이동 간격(초). 되감기·앞으로가 같은 값을 쓴다 (D-011).
  /// TODO(F9): 앱 전체 값으로 저장해 껐다 켜도 유지.
  int _stepSeconds = 1;

  /// 지금 보여 줄 자막 문장 목록.
  /// TODO(F5-2·F5-3): 영상 옆 자막 자동 불러오기·파일 고르기. 그 전까지는 시험용 자막.
  final SubtitleTrack _subtitle = loadSampleSubtitle();

  @override
  void initState() {
    super.initState();
    _service.open(widget.uri);
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  /// 되감기·앞으로 — 버튼과 두 번 톡톡이 모두 여기로 온다 (D-008: 둘은 똑같이 동작).
  void _seekStep({required bool forward}) {
    // 누름 반응: 아주 짧은 진동 — 화면을 안 봐도 눌렸는지 알게 (UIUX 2장, D-013).
    // TODO(F9·S3): 설정에서 진동 끄기.
    HapticFeedback.lightImpact();
    _service.seekStep(
      step: Duration(seconds: _stepSeconds),
      forward: forward,
    );
  }

  Future<void> _pickStep() async {
    final int? picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: const Color(0xFF202020),
      builder: (context) => _StepPicker(current: _stepSeconds),
    );
    if (picked != null) setState(() => _stepSeconds = picked);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 재생 화면 바탕은 검정 (UIUX 8장).
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Video(
                    controller: _service.videoController,
                    // media_kit 기본 조작 버튼은 끈다. 기본 버튼에는 두 번 톡톡 10초 이동 같은
                    // 우리 규칙(D-004·D-008)과 다른 동작이 들어 있어서, 버튼은 직접 만든다.
                    controls: NoVideoControls,
                    // media_kit이 스스로 그리는 자막은 끈다. 자막은 앱이 직접 그린다 (D-012) —
                    // 둘 다 켜 두면 영상 안 자막(MKV)이 있을 때 자막이 두 번 겹쳐 보인다.
                    subtitleViewConfiguration: const SubtitleViewConfiguration(
                      visible: false,
                    ),
                  ),
                  // 자막: 영상 칸 맨 아래 가운데. 영상 칸 안에만 그리므로
                  // 아래쪽 조작 버튼과 겹치지 않는다 (F5-9).
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 12,
                    child: Center(
                      child: SubtitleLayer(
                        track: _subtitle,
                        positionStream: _service.positionStream,
                        initialPosition: _service.position,
                        // TODO(F6): 자막 싱크 값.
                      ),
                    ),
                  ),
                  _DoubleTapZones(onSeek: _seekStep),
                ],
              ),
            ),
            _TimeRow(service: _service),
            _SeekRow(
              service: _service,
              stepSeconds: _stepSeconds,
              onSeek: _seekStep,
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _PillButton(
                label: '간격 $_stepSeconds초',
                onPressed: _pickStep,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 영상 위 왼쪽 절반 = 되감기, 오른쪽 절반 = 앞으로 (두 번 톡톡, F4-7, D-008).
///
/// 밀기·길게 누르기 같은 다른 제스처는 일부러 넣지 않는다 (D-008).
/// 한 번 누르기(버튼 보이기/숨기기)는 F3에서 추가한다.
class _DoubleTapZones extends StatelessWidget {
  const _DoubleTapZones({required this.onSeek});

  final void Function({required bool forward}) onSeek;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onDoubleTap: () => onSeek(forward: false),
          ),
        ),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onDoubleTap: () => onSeek(forward: true),
          ),
        ),
      ],
    );
  }
}

/// 지금 위치 / 전체 길이 (0.1초 단위, UIUX 1장).
class _TimeRow extends StatelessWidget {
  const _TimeRow({required this.service});

  final PlayerService service;

  @override
  Widget build(BuildContext context) {
    // 시간 숫자는 폭이 같은 숫자로 — 숫자가 바뀔 때 글자가 좌우로 흔들리지 않게 (UIUX 1장).
    const TextStyle timeStyle = TextStyle(
      color: Colors.white,
      fontSize: 18,
      fontFeatures: [FontFeature.tabularFigures()],
    );

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: StreamBuilder<Duration>(
        stream: service.positionStream,
        initialData: service.position,
        builder: (context, snapshot) {
          final Duration total = service.duration;
          final Duration position = snapshot.data ?? Duration.zero;
          return Text(
            '${formatPlayTime(position, total: total)} / '
            '${formatPlayTime(total, total: total)}',
            style: timeStyle,
          );
        },
      ),
    );
  }
}

/// ⟲ n초   ▶‖   n초 ⟳  (SCREENS S2 세로 1줄, 버튼 64dp 이상 — UIUX 2장).
class _SeekRow extends StatelessWidget {
  const _SeekRow({
    required this.service,
    required this.stepSeconds,
    required this.onSeek,
  });

  final PlayerService service;
  final int stepSeconds;
  final void Function({required bool forward}) onSeek;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _SeekButton(
            forward: false,
            stepSeconds: stepSeconds,
            onPressed: () => onSeek(forward: false),
          ),
          const SizedBox(width: 24),
          StreamBuilder<bool>(
            stream: service.playingStream,
            initialData: service.isPlaying,
            builder: (context, snapshot) {
              final bool playing = snapshot.data ?? false;
              return IconButton(
                iconSize: 48,
                constraints: const BoxConstraints(minWidth: 64, minHeight: 64),
                color: Colors.white,
                onPressed: service.playOrPause,
                icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                tooltip: playing ? '일시정지' : '재생',
              );
            },
          ),
          const SizedBox(width: 24),
          _SeekButton(
            forward: true,
            stepSeconds: stepSeconds,
            onPressed: () => onSeek(forward: true),
          ),
        ],
      ),
    );
  }
}

/// 되감기·앞으로 버튼. 버튼에 지금 간격이 늘 보인다 (F4-1, UIUX 1-2).
class _SeekButton extends StatelessWidget {
  const _SeekButton({
    required this.forward,
    required this.stepSeconds,
    required this.onPressed,
  });

  final bool forward;
  final int stepSeconds;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    // 앞으로 아이콘은 되감기 아이콘을 좌우로 뒤집어 쓴다 (모양을 맞추려고).
    final Widget icon = Transform.flip(
      flipX: forward,
      child: const Icon(Icons.replay, size: 32, color: Colors.white),
    );
    final Widget label = Text(
      '$stepSeconds초',
      style: const TextStyle(color: Colors.white, fontSize: 18),
    );
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 96, minHeight: 64),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: forward
              ? [label, const SizedBox(width: 6), icon]
              : [icon, const SizedBox(width: 6), label],
        ),
      ),
    );
  }
}

/// 작은 알약 모양 버튼 (예: [간격 1초]). 48dp 이상 (UIUX 2장).
class _PillButton extends StatelessWidget {
  const _PillButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        minimumSize: const Size(96, 48),
        side: const BorderSide(color: Colors.white38),
      ),
      child: Text(label, style: const TextStyle(fontSize: 16)),
    );
  }
}

/// S2-c 이동 간격 고르기: 1~10초, 누르면 바로 적용·닫힘, 지금 값은 강조색 (SCREENS S2-c).
class _StepPicker extends StatelessWidget {
  const _StepPicker({required this.current});

  final int current;

  @override
  Widget build(BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.primary;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '이동 간격',
              style: TextStyle(color: Colors.white, fontSize: 18),
            ),
            const SizedBox(height: 12),
            // 한 줄에 5개씩 두 줄 (SCREENS S2-c): 버튼 5개 + 사이 4칸 너비로 고정.
            SizedBox(
              width: 56 * 5 + 8 * 4,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (int sec = 1; sec <= 10; sec++)
                    SizedBox(
                      width: 56,
                      height: 56,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(sec),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          backgroundColor: sec == current ? accent : null,
                          foregroundColor: sec == current
                              ? Colors.black
                              : Colors.white,
                          side: BorderSide(
                            color: sec == current ? accent : Colors.white38,
                          ),
                        ),
                        child: Text(
                          '$sec',
                          style: const TextStyle(fontSize: 18),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Text('초', style: TextStyle(color: Colors.white70)),
          ],
        ),
      ),
    );
  }
}
