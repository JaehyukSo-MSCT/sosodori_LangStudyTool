import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

import 'common/haptics.dart';
import 'features/home/home_screen.dart';
import 'services/settings_store.dart';

Future<void> main() async {
  // 재생 엔진(mpv)을 앱이 뜨기 전에 준비한다. 이걸 빼면 첫 영상을 열 때 오류가 난다.
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  // 저장된 값(간격·싱크 등)을 먼저 모두 읽어 둔다 — 화면이 처음값으로 깜빡이지 않게 (F9).
  final SettingsStore store = await SettingsStore.open();
  Haptics.enabled = store.app.haptics; // 설정의 "누를 때 진동" (S3)
  _addEngineLicenses();
  runApp(LangStudyApp(store: store));
}

/// 설정 → 오픈소스 라이선스(S3)에 재생 엔진의 라이선스를 더한다.
///
/// Flutter 라이선스 화면은 Dart 패키지(media_kit 등, MIT)의 라이선스만 저절로 모은다.
/// 그 패키지가 넣어 주는 미리 만든 재생 엔진(mpv·FFmpeg, media_kit_libs_android_video)은
/// 따로 적어야 한다. 어떤 라이선스 조건(LGPL/GPL)으로 빌드됐는지는 그 빌드 설정에 달려 있어,
/// 스토어 공개를 정할 때(U-004, D-002 주의) 정확히 확인한다.
void _addEngineLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks(
      ['mpv'],
      'mpv — 영상 재생 엔진 (https://mpv.io)\n'
      'mpv는 GPLv2 이상 또는 LGPLv2.1 이상으로 배포되며, 이 앱에 든 빌드의 조건은 '
      'media_kit_libs_android_video(https://github.com/media-kit/media-kit)의 빌드 설정을 따른다.',
    );
    yield const LicenseEntryWithLineBreaks(
      ['FFmpeg'],
      'FFmpeg — 영상·소리 해독 (https://ffmpeg.org)\n'
      'FFmpeg는 LGPLv2.1 이상(일부 기능은 GPL)으로 배포되며, 이 앱에 든 빌드의 조건은 '
      'media_kit_libs_android_video의 빌드 설정을 따른다.',
    );
  });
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
