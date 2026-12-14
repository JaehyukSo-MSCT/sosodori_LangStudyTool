import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../common/saved_settings.dart';

/// 껐다 켜도 남는 값을 폰에 저장하는 **단 하나의 창구** (F9, D-019).
///
/// shared_preferences(Flutter 팀 공식 라이브러리)의 "미리 읽어 두기" 방식을 쓴다:
/// 앱이 켜질 때 한 번 모두 읽어 두고, 읽기는 그 자리에서 바로, 쓰기는 뒤에서 조용히 한다.
/// 그래서 재생 화면이 열리자마자 저장된 간격·싱크가 깜빡임 없이 보인다.
///
/// 저장 칸(키):
/// - `app` → [AppPrefs] JSON
/// - `video:<영상 주소>` → [VideoPrefs] JSON. 영상 주소는 파일 고르기 창이 준 `content://…`.
class SettingsStore {
  SettingsStore._(this._prefs);

  final SharedPreferencesWithCache _prefs;

  static const String _appKey = 'app';
  static const String _videoPrefix = 'video:';

  static Future<SettingsStore> open() async {
    final SharedPreferencesWithCache prefs =
        await SharedPreferencesWithCache.create(
          cacheOptions: const SharedPreferencesWithCacheOptions(),
        );
    return SettingsStore._(prefs);
  }

  AppPrefs get app => AppPrefs.fromJson(_read(_appKey));

  Future<void> saveApp(AppPrefs value) =>
      _prefs.setString(_appKey, jsonEncode(value.toJson()));

  /// 처음 여는 영상이면 처음값([VideoPrefs] 기본값).
  VideoPrefs video(String videoUri) =>
      VideoPrefs.fromJson(_read('$_videoPrefix$videoUri'));

  Future<void> saveVideo(String videoUri, VideoPrefs value) =>
      _prefs.setString('$_videoPrefix$videoUri', jsonEncode(value.toJson()));

  Object? _read(String key) {
    final String? text = _prefs.getString(key);
    if (text == null) return null;
    try {
      return jsonDecode(text);
    } on FormatException {
      return null; // 망가진 값은 처음값으로 (saved_settings.dart 설명)
    }
  }
}
