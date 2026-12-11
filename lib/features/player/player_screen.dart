import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../common/time_format.dart';
import '../../services/player_service.dart';

/// F1 뼈대용 시험 영상.
///
/// 영상 열기(F2)가 생기기 전까지 쓰는 **임시** 주소다. 저작권 문제가 없는
/// 공개 영상(Sintel 예고편 52초, Blender Foundation, CC BY 3.0)을 인터넷에서 바로 재생한다.
/// 영상 파일을 저장소에 넣지 않기 위해 주소로 연다 (CLAUDE.md 4장).
/// 처음 쓴 구글 예제 주소는 2026-12 기준 403(접근 거부)이라 Blender 공식 주소로 바꿨다.
/// F2에서 폰 저장소의 영상을 고르게 되면 이 상수는 지운다.
const String kF1SampleVideoUrl =
    'https://download.blender.org/durian/trailer/sintel_trailer-480p.mp4';

/// S2 재생 화면의 뼈대 (F1). 영상 + 재생/일시정지 + 0.1초 단위 시간 표시만 있다.
/// 아래 줄 버튼(되감기·앞으로·간격·A-B·속도)은 F3·F4 이후에 SCREENS.md S2대로 채운다.
class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.uri});

  final String uri;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  final PlayerService _service = PlayerService();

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 재생 화면 바탕은 검정 (UIUX 8장).
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Video(
                controller: _service.videoController,
                // media_kit 기본 조작 버튼은 끈다. 기본 버튼에는 두 번 톡톡 10초 이동 같은
                // 우리 규칙(D-004·D-008)과 다른 동작이 들어 있어서, 버튼은 직접 만든다.
                controls: NoVideoControls,
              ),
            ),
            _BottomBar(service: _service),
          ],
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.service});

  final PlayerService service;

  @override
  Widget build(BuildContext context) {
    // 시간 숫자는 폭이 같은 숫자로 — 숫자가 바뀔 때 글자가 좌우로 흔들리지 않게 (UIUX 1장).
    const TextStyle timeStyle = TextStyle(
      color: Colors.white,
      fontSize: 16,
      fontFeatures: [FontFeature.tabularFigures()],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          StreamBuilder<bool>(
            stream: service.playingStream,
            initialData: service.isPlaying,
            builder: (context, snapshot) {
              final bool playing = snapshot.data ?? false;
              return IconButton(
                // 되감기·재생·앞으로는 64dp 이상 (UIUX 2장).
                iconSize: 48,
                constraints: const BoxConstraints(minWidth: 64, minHeight: 64),
                color: Colors.white,
                onPressed: service.playOrPause,
                icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                tooltip: playing ? '일시정지' : '재생',
              );
            },
          ),
          const SizedBox(width: 8),
          StreamBuilder<Duration>(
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
        ],
      ),
    );
  }
}
