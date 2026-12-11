import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

import 'features/player/player_screen.dart';

void main() {
  // 재생 엔진(mpv)을 앱이 뜨기 전에 준비한다. 이걸 빼면 첫 영상을 열 때 오류가 난다.
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  runApp(const LangStudyApp());
}

/// 앱 이름은 아직 미정(U-001)이라 임시로 LangStudyTool을 쓴다.
class LangStudyApp extends StatelessWidget {
  const LangStudyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LangStudyTool',
      debugShowCheckedModeBanner: false,
      // 밤 공부에 눈부시지 않게 어두운 테마, 강조색은 노란색 (UIUX 8장, D-013).
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.yellow,
          brightness: Brightness.dark,
        ),
      ),
      // F1 뼈대: 홈(최근 목록, S1)이 생기기 전까지는 바로 재생 화면을 띄운다.
      home: const PlayerScreen(uri: kF1SampleVideoUrl),
    );
  }
}
