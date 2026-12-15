import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// 고른 파일 하나: 주소 · 보여 줄 이름 · 크기(모르면 null).
class PickedFile {
  const PickedFile({required this.uri, required this.name, this.size});

  /// 안드로이드에서는 `content://…` 주소. 재생 엔진(media_kit)이 이 주소를 바로 연다.
  final String uri;
  final String name;
  final int? size;
}

/// 폰의 파일 고르기 창을 여는 **단 하나의 창구** (F2-1·F5-3, D-018).
///
/// 안드로이드 쪽 코드는 `android/.../MainActivity.kt`에 있다. 라이브러리를 쓰지 않고
/// 직접 만든 이유(큰 영상을 복사하지 않으려고)는 그 파일 맨 위 설명을 본다.
/// 아이폰은 아직 없다 — 아이폰 작업(U-002) 때 같은 이름의 기능을 아이폰 쪽에 만든다.
class FileService {
  const FileService();

  static const MethodChannel _channel = MethodChannel('langstudytool/files');

  /// 영상 고르기. 사용자가 그냥 닫으면 null.
  Future<PickedFile?> pickVideo() => _pick('pickVideo');

  /// 자막 고르기 (SMI·SRT·ASS·SSA·VTT·SUB·TXT). 사용자가 그냥 닫으면 null.
  Future<PickedFile?> pickSubtitle() => _pick('pickSubtitle');

  /// 파일 내용을 통째로 읽는다 (자막용 — 20MB 넘으면 실패).
  Future<Uint8List> readBytes(String uri) async {
    _checkPlatform();
    final Uint8List? bytes = await _channel.invokeMethod<Uint8List>(
      'readBytes',
      {'uri': uri},
    );
    if (bytes == null) throw PlatformException(code: 'read_failed');
    return bytes;
  }

  /// 주소마다 "아직 열리는지" (최근 목록 카드용). 순서는 [uris]와 같다.
  /// 파일이 지워졌거나 옮겨졌거나 읽기 권한이 풀렸으면 false.
  /// `content://`가 아닌 주소(개발용 인터넷 시험 영상)는 확인하지 않고 true.
  Future<List<bool>> canOpenAll(List<String> uris) async {
    final List<String> local = [
      for (final String u in uris)
        if (u.startsWith('content://')) u,
    ];
    if (local.isEmpty) return [for (final _ in uris) true];
    _checkPlatform();
    final List<Object?>? answers = await _channel.invokeListMethod<Object?>(
      'canOpenAll',
      {'uris': local},
    );
    final Map<String, bool> byUri = {
      for (int i = 0; i < local.length; i++)
        local[i]: answers != null && i < answers.length && answers[i] == true,
    };
    return [for (final String u in uris) byUri[u] ?? true];
  }

  /// 폴더 한 번 허락 (F5-2, D-020). 고른 폴더의 주소·이름, 그냥 닫으면 null.
  /// [near]: 지금 영상 주소 — 알 수 있으면 그 영상이 든 폴더에서 창을 연다.
  Future<PickedFile?> pickFolder({String? near}) async {
    _checkPlatform();
    final Map<Object?, Object?>? m = await _channel
        .invokeMethod<Map<Object?, Object?>>('pickFolder', {'near': near});
    if (m == null) return null;
    return PickedFile(uri: m['uri']! as String, name: m['name']! as String);
  }

  /// 허락받은 폴더들(하위 폴더 포함) 안의 자막 파일들. 권한이 풀린 폴더는 건너뛴다.
  Future<List<PickedFile>> listSubtitleFiles(List<String> folders) async {
    if (folders.isEmpty) return const [];
    _checkPlatform();
    final List<Object?>? list = await _channel.invokeListMethod<Object?>(
      'listSubtitleFiles',
      {'trees': folders},
    );
    return [
      for (final Object? e in list ?? const [])
        if (e is Map)
          PickedFile(uri: e['uri']! as String, name: e['name']! as String),
    ];
  }

  /// 허락했던 폴더의 계속 읽기 권한을 돌려준다 (설정 화면에서 폴더 빼기).
  Future<void> releaseFolder(String folderUri) async {
    _checkPlatform();
    await _channel.invokeMethod<void>('releaseFolder', {'uri': folderUri});
  }

  /// 앱 버전 글자 (`1.0.0 (1)`) — 설정 화면 "앱 정보". 라이브러리 없이 안드로이드에 직접 묻는다.
  Future<String> appVersion() async {
    _checkPlatform();
    return await _channel.invokeMethod<String>('appVersion') ?? '?';
  }

  Future<PickedFile?> _pick(String method) async {
    _checkPlatform();
    final Map<Object?, Object?>? m = await _channel
        .invokeMethod<Map<Object?, Object?>>(method);
    if (m == null) return null;
    return PickedFile(
      uri: m['uri']! as String,
      name: m['name']! as String,
      size: (m['size'] as num?)?.toInt(),
    );
  }

  static void _checkPlatform() {
    if (!Platform.isAndroid) {
      throw UnsupportedError('파일 고르기는 아직 안드로이드에서만 됩니다');
    }
  }
}
