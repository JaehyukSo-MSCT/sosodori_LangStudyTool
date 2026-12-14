import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/file_service.dart';
import '../../services/settings_store.dart';
import '../player/player_screen.dart';

/// S1 홈 — 지금은 [+ 영상 열기]만 있다 (F2-1).
///
/// 최근 본 영상 목록(F2-3·F2-4)과 ⚙ 설정(S3)은 아직 없어서, SCREENS S1의
/// "목록이 비어 있을 때" 모습(가운데 안내 + [영상 열기])을 늘 보여 준다.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.store});

  final SettingsStore store;

  static const FileService _files = FileService();

  Future<void> _openVideo(BuildContext context) async {
    final PickedFile? picked;
    try {
      picked = await _files.pickVideo();
    } on PlatformException catch (e) {
      if (!context.mounted) return;
      _tell(context, e.message ?? '파일 고르기 창을 열 수 없습니다');
      return;
    } on UnsupportedError catch (e) {
      if (!context.mounted) return;
      _tell(context, '${e.message}');
      return;
    }
    if (picked == null || !context.mounted) return; // 그냥 닫음
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            PlayerScreen(uri: picked!.uri, title: picked.name, store: store),
      ),
    );
  }

  /// 개발용: 인터넷 시험 영상 + 시험용 자막. 가상 폰에는 영상 파일이 없어서 둔다.
  /// 정식(release) 빌드에는 안 보인다.
  void _openSample(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerScreen(
          uri: kSampleVideoUrl,
          title: 'sintel_trailer-480p.mp4',
          store: store,
          useSampleSubtitle: true,
        ),
      ),
    );
  }

  static void _tell(BuildContext context, String text) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('LangStudyTool')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('영상을 열어 공부를 시작하세요', style: TextStyle(fontSize: 18)),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () => _openVideo(context),
                style: FilledButton.styleFrom(minimumSize: const Size(200, 56)),
                icon: const Icon(Icons.add),
                label: const Text('영상 열기', style: TextStyle(fontSize: 18)),
              ),
              if (kDebugMode) ...[
                const SizedBox(height: 32),
                TextButton(
                  onPressed: () => _openSample(context),
                  child: const Text('개발용: 시험 영상 (인터넷)'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
