import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/haptics.dart';
import '../../common/playback_speed.dart';
import '../../common/saved_settings.dart';
import '../../services/file_service.dart';
import '../../services/settings_store.dart';
import '../player/subtitles/same_name_subtitle.dart';
import '../player/subtitles/subtitle_decoder.dart';
import '../player/subtitles/subtitle_settings.dart';

/// S3 설정 화면 (F9-4, SCREENS S3).
///
/// 앱 전체 값(간격·속도·진동·글자 크기·인코딩)을 보고 바꾸고, 저장된 값을 정리한다.
/// 바꾸면 **바로 저장**한다 (저장 버튼 없음 — 재생 화면과 같은 규칙).
/// 재생 화면에서 열었으면, 돌아갈 때 재생 화면이 바뀐 값을 다시 읽는다.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.store,
    this.fromPlayer = false,
  });

  final SettingsStore store;

  /// 재생 화면의 ⋮에서 열었는지. 그때는 "저장된 값 지우기"를 막는다 —
  /// 열려 있는 영상의 값을 지워도 재생 화면이 곧 다시 저장해 버려서, 지운 것처럼 보이지 않기 때문.
  final bool fromPlayer;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const FileService _files = FileService();

  late AppPrefs _app;
  late List<String> _folders;
  String _version = '';

  @override
  void initState() {
    super.initState();
    _app = widget.store.app;
    _folders = widget.store.subtitleFolders;
    _files
        .appVersion()
        .then((v) {
          if (mounted) setState(() => _version = v);
        })
        .catchError((Object _) {});
  }

  void _change(AppPrefs next) {
    Haptics.enabled = next.haptics; // 진동을 끄는 그 순간부터 안 울리게 먼저 바꾼다
    Haptics.tap();
    setState(() => _app = next);
    widget.store.saveApp(next);
  }

  Future<void> _addFolder() async {
    final PickedFile? folder;
    try {
      folder = await _files.pickFolder();
    } on PlatformException catch (e) {
      _tell(e.message ?? '폴더 고르기 창을 열 수 없습니다');
      return;
    } on UnsupportedError catch (e) {
      _tell('${e.message}');
      return;
    }
    if (folder == null) return;
    await widget.store.addSubtitleFolder(folder.uri);
    if (mounted) setState(() => _folders = widget.store.subtitleFolders);
  }

  Future<void> _removeFolder(String uri) async {
    final bool ok = await _confirm(
      title: '이 폴더를 뺄까요?',
      detail:
          '${folderLabel(uri)}\n이 폴더의 영상은 같은 이름 자막을 저절로 찾지 않습니다. 이미 붙은 자막과 폴더 안 파일은 그대로입니다.',
      action: '빼기',
    );
    if (!ok) return;
    await widget.store.removeSubtitleFolder(uri);
    try {
      await _files.releaseFolder(uri);
    } on Object {
      // 권한 돌려주기에 실패해도 목록에서는 뺀다
    }
    if (mounted) setState(() => _folders = widget.store.subtitleFolders);
  }

  Future<void> _clearVideoPrefs() async {
    final bool ok = await _confirm(
      title: '영상별 저장값을 지울까요?',
      detail:
          '모든 영상의 자막 파일·싱크·언어·구간 반복이 처음값으로 돌아갑니다. 되돌릴 수 없습니다.\n'
          '최근 목록·마지막 위치·위의 설정은 그대로입니다.',
      action: '지우기',
    );
    if (!ok) return;
    await widget.store.clearAllVideoPrefs();
    _tell('영상별 저장값을 지웠습니다');
  }

  Future<void> _clearRecent() async {
    final bool ok = await _confirm(
      title: '최근 목록을 비울까요?',
      detail:
          '홈의 최근 본 영상 카드와 마지막 위치가 모두 사라집니다. 되돌릴 수 없습니다.\n'
          '폰에 있는 영상 파일은 지우지 않습니다.',
      action: '비우기',
    );
    if (!ok) return;
    await widget.store.clearRecent();
    _tell('최근 목록을 비웠습니다');
  }

  Future<bool> _confirm({
    required String title,
    required String detail,
    required String action,
  }) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(detail),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('그대로 두기'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  void _tell(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('설정')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const _Section('재생'),
          _Label('이동 간격', hint: '되감기·앞으로 한 번에 움직이는 시간'),
          _Choices<int>(
            values: [for (int s = 1; s <= 10; s++) s],
            selected: _app.stepSeconds,
            label: (s) => '$s초',
            onSelected: (s) => _change(_app.copyWith(stepSeconds: s)),
          ),
          _Label('속도', hint: '마지막으로 고른 속도가 다음 영상에도 쓰입니다'),
          _Choices<double>(
            values: kPlaybackSpeeds,
            selected: _app.speed,
            label: formatSpeed,
            onSelected: (s) => _change(_app.copyWith(speed: s)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('누를 때 진동'),
            subtitle: const Text('버튼을 누르면 아주 짧게 진동'),
            value: _app.haptics,
            onChanged: (v) => _change(_app.copyWith(haptics: v)),
          ),
          const _Section('자막'),
          _Label('글자 크기'),
          _Choices<SubtitleSize>(
            values: SubtitleSize.values,
            selected: _app.subtitleSize,
            label: (s) => s.label,
            onSelected: (s) => _change(_app.copyWith(subtitleSize: s)),
          ),
          _Label('글자 인코딩', hint: '자막 글자가 깨질 때만 바꾸세요. 보통은 자동'),
          _Choices<SubtitleEncoding>(
            values: SubtitleEncoding.values,
            selected: _app.subtitleEncoding,
            label: (e) => e.label,
            onSelected: (e) => _change(_app.copyWith(subtitleEncoding: e)),
          ),
          const _Section('자막 찾는 폴더'),
          const Text(
            '여기 있는 폴더(하위 폴더 포함)의 영상은 같은 이름 자막(영화.smi 등)이 저절로 붙습니다.',
            style: TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 8),
          if (_folders.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('아직 없음', style: TextStyle(color: Colors.white54)),
            ),
          for (final String f in _folders)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.folder_outlined),
              title: Text(folderLabel(f)),
              trailing: OutlinedButton(
                onPressed: () => _removeFolder(f),
                child: const Text('빼기'),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _addFolder,
              icon: const Icon(Icons.create_new_folder_outlined),
              label: const Text('폴더 추가'),
            ),
          ),
          const _Section('저장된 값'),
          if (widget.fromPlayer)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                '영상을 보는 중에는 지울 수 없습니다. 홈 화면의 설정에서 하세요.',
                style: TextStyle(color: Colors.white54),
              ),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            enabled: !widget.fromPlayer,
            leading: const Icon(Icons.delete_sweep_outlined),
            title: const Text('영상별 저장값 지우기'),
            subtitle: const Text('자막 파일·싱크·언어·구간 반복'),
            onTap: _clearVideoPrefs,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            enabled: !widget.fromPlayer,
            leading: const Icon(Icons.playlist_remove),
            title: const Text('최근 목록 비우기'),
            subtitle: const Text('영상 파일은 지우지 않습니다'),
            onTap: _clearRecent,
          ),
          const _Section('앱 정보'),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.info_outline),
            title: const Text('버전'),
            trailing: Text(_version, style: const TextStyle(fontSize: 16)),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.description_outlined),
            title: const Text('오픈소스 라이선스'),
            subtitle: const Text('mpv · FFmpeg · Flutter 등'),
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'LangStudyTool',
              applicationVersion: _version,
            ),
          ),
        ],
      ),
    );
  }
}

/// 묶음 제목 (재생 · 자막 · …).
class _Section extends StatelessWidget {
  const _Section(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 4),
    child: Text(
      title,
      style: TextStyle(
        color: Theme.of(context).colorScheme.primary,
        fontSize: 15,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
}

/// 항목 이름 + (있으면) 작은 설명.
class _Label extends StatelessWidget {
  const _Label(this.text, {this.hint});

  final String text;
  final String? hint;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: const TextStyle(fontSize: 16)),
        if (hint != null)
          Text(
            hint!,
            style: const TextStyle(color: Colors.white54, fontSize: 13),
          ),
      ],
    ),
  );
}

/// 고르기 단추 줄. 지금 값은 강조색으로 채움 (UIUX 2장 상태 표시).
class _Choices<T> extends StatelessWidget {
  const _Choices({
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.primary;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final T v in values)
          ChoiceChip(
            label: Text(label(v)),
            selected: v == selected,
            showCheckmark: false,
            // 기본 ChoiceChip의 "선택됨"은 흐린 색이라, 재생 화면 판과 같게 강조색으로 채운다.
            selectedColor: accent,
            labelStyle: TextStyle(
              color: v == selected ? Colors.black : Colors.white,
              fontSize: 15,
            ),
            side: BorderSide(color: v == selected ? accent : Colors.white38),
            onSelected: (_) => onSelected(v),
          ),
      ],
    );
  }
}
