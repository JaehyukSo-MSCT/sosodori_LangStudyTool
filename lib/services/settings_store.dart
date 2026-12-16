import 'dart:convert';

import 'package:flutter/foundation.dart' show Listenable, ValueNotifier;
import 'package:shared_preferences/shared_preferences.dart';

import '../common/recent_videos.dart';
import '../common/saved_settings.dart';
import '../features/player/subtitles/same_name_subtitle.dart';

/// 껐다 켜도 남는 값을 폰에 저장하는 **단 하나의 창구** (F9, D-019).
///
/// shared_preferences(Flutter 팀 공식 라이브러리)의 "미리 읽어 두기" 방식을 쓴다:
/// 앱이 켜질 때 한 번 모두 읽어 두고, 읽기는 그 자리에서 바로, 쓰기는 뒤에서 조용히 한다.
/// 그래서 재생 화면이 열리자마자 저장된 간격·싱크가 깜빡임 없이 보인다.
///
/// 저장 칸(키):
/// - `app` → [AppPrefs] JSON
/// - `video:<영상 주소>` → [VideoPrefs] JSON. 영상 주소는 파일 고르기 창이 준 `content://…`.
/// - `recent` → [RecentVideo] 목록 JSON (최근 본 영상 + 마지막 위치)
/// - `subtitleFolders` → 같은 이름 자막을 찾을 허락 폴더 주소 목록 (F5-2, D-020)
class SettingsStore {
  SettingsStore._(this._prefs);

  final SharedPreferencesWithCache _prefs;

  static const String _appKey = 'app';
  static const String _videoPrefix = 'video:';
  static const String _recentKey = 'recent';
  static const String _foldersKey = 'subtitleFolders';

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

  /// 최근 본 영상 목록, 최근 것이 맨 앞 (F2-3). 마지막 위치도 여기 있다 (F9-1).
  List<RecentVideo> get recent => RecentVideos.fromJson(_read(_recentKey));

  /// 최근 목록이 바뀔 때마다 울린다. 홈 화면이 듣고 카드를 다시 그린다.
  ///
  /// 왜 필요한가: 재생 화면에서 뒤로 가면 홈이 먼저 다시 보이고, 재생 화면의 마지막
  /// 위치 저장은 그 **뒤에**(화면이 완전히 닫힐 때) 일어난다. 홈이 돌아온 순간에만 읽으면
  /// 카드에 몇 초 전 위치가 남는다 (가상 폰에서 확인, 2026-12-15).
  Listenable get recentChanges => _recentVersion;
  final ValueNotifier<int> _recentVersion = ValueNotifier<int>(0);

  Future<void> _saveRecent(List<RecentVideo> list) {
    final Future<void> done = _prefs.setString(
      _recentKey,
      jsonEncode(RecentVideos.toJson(list)),
    );
    _recentVersion.value++; // 미리 읽어 둔 값은 이미 바뀌었으므로 바로 알린다
    return done;
  }

  /// 영상을 열 때 — 목록 맨 앞으로. 전에 본 영상이면 마지막 위치는 그대로 둔다.
  Future<void> markOpened(String uri, String name) => _saveRecent(
    RecentVideos.opened(recent, uri: uri, name: name, now: DateTime.now()),
  );

  /// 파일 고르기 창으로 영상을 골랐을 때 — 재생 화면을 열기 전에 부른다.
  /// 같은 파일을 다른 주소로 다시 골랐으면 예전 줄과 영상마다 저장한 값(자막·싱크·구간)을
  /// 새 주소로 옮긴다 ([RecentVideos.picked]).
  Future<void> markPicked(String uri, String name, int? size) async {
    final PickedResult r = RecentVideos.picked(
      recent,
      uri: uri,
      name: name,
      size: size,
      now: DateTime.now(),
    );
    // 가장 최근에 본 예전 주소의 값부터 — 새 주소에 이미 값이 있으면 그대로 둔다.
    for (final String from in r.movedFrom) {
      final Object? oldPrefs = _read('$_videoPrefix$from');
      if (oldPrefs != null && _read('$_videoPrefix$uri') == null) {
        await _prefs.setString('$_videoPrefix$uri', jsonEncode(oldPrefs));
      }
      await _prefs.remove('$_videoPrefix$from');
    }
    await _saveRecent(r.list);
  }

  /// 재생 중 마지막 위치 저장 (F9-1·F9-5). 재생 화면이 몇 초마다 부른다.
  Future<void> savePosition(String uri, Duration position, Duration duration) =>
      _saveRecent(
        RecentVideos.withPosition(
          recent,
          uri: uri,
          position: position,
          duration: duration,
        ),
      );

  /// 목록에서 지우기 (F2-4). 영상 파일과 영상마다 저장한 자막 값은 그대로 둔다 —
  /// 같은 영상을 다시 열면 자막·싱크가 돌아오도록.
  Future<void> removeRecent(String uri) =>
      _saveRecent(RecentVideos.removed(recent, uri));

  /// 같은 이름 자막을 찾을 허락 폴더들 (F5-2, D-020).
  List<String> get subtitleFolders =>
      subtitleFoldersFromJson(_read(_foldersKey));

  Future<void> addSubtitleFolder(String folderUri) => _prefs.setString(
    _foldersKey,
    jsonEncode(withSubtitleFolder(subtitleFolders, folderUri)),
  );

  /// 설정 화면 "자막 찾는 폴더"에서 빼기.
  Future<void> removeSubtitleFolder(String folderUri) => _prefs.setString(
    _foldersKey,
    jsonEncode(withoutSubtitleFolder(subtitleFolders, folderUri)),
  );

  /// 설정 화면 "영상별 저장값 지우기": 모든 영상의 자막 파일·싱크·언어·구간 반복을 처음값으로.
  /// 최근 목록·마지막 위치·앱 전체 값은 그대로.
  Future<void> clearAllVideoPrefs() async {
    for (final String key in _prefs.keys.toList()) {
      if (key.startsWith(_videoPrefix)) await _prefs.remove(key);
    }
  }

  /// 설정 화면 "최근 목록 비우기". 영상 파일과 영상마다 값은 그대로.
  Future<void> clearRecent() => _saveRecent(const []);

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
