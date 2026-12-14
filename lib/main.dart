import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

import 'features/home/home_screen.dart';
import 'services/settings_store.dart';

Future<void> main() async {
  // 재생 엔진(mpv)을 앱이 뜨기 전에 준비한다. 이걸 빼면 첫 영상을 열 때 오류가 난다.
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  // 저장된 값(간격·싱크 등)을 먼저 모두 읽어 둔다 — 화면이 처음값으로 깜빡이지 않게 (F9).
  final SettingsStore store = await SettingsStore.open();
  runApp(LangStudyApp(store: store));
}

/// 앱 이름은 아직 미정(U-001)이라 임시로 LangStudyTool을 쓴다.
class LangStudyApp extends StatelessWidget {
  const LangStudyApp({super.key, required this.store});

  final SettingsStore store;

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
      home: HomeScreen(store: store),
    );
  }
}
