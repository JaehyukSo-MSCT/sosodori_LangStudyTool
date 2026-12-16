import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/recent_videos.dart';
import '../../common/time_format.dart';
import '../../services/file_service.dart';
import '../../services/settings_store.dart';
import '../player/player_screen.dart';
import '../settings/settings_screen.dart';

/// S1 홈 — [+ 영상 열기] + 최근 본 영상 목록 (F2-1·F2-3·F2-4).
///
/// 목록이 비어 있으면 SCREENS S1대로 가운데 안내 + [영상 열기]만 보인다.
/// ⚙ 설정(S3)은 아직 없다.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store});

  final SettingsStore store;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  static const FileService _files = FileService();

  List<RecentVideo> _recent = const [];

  /// 열 수 없는 영상(지워짐·옮겨짐·권한 풀림)의 주소. 카드를 흐리게 한다 (S1).
  Set<String> _missing = {};

  @override
  void initState() {
    super.initState();
    _recent = widget.store.recent;
    _checkFiles();
    // 재생 화면이 위치를 저장할 때마다 카드도 따라 바뀐다 (settings_store.dart의 설명).
    widget.store.recentChanges.addListener(_onRecentChanged);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.store.recentChanges.removeListener(_onRecentChanged);
    super.dispose();
  }

  /// 다른 앱(파일 관리자 등)에 다녀오면 파일이 지워졌을 수 있어 다시 확인한다.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkFiles();
  }

  /// 최근 목록이 바뀌었다는 알림. 바로 다시 그리지 않고 **다음 장면에서** 그린다 —
  /// 이 알림은 재생 화면이 열리는 순간(initState의 markOpened)과 닫히는 순간(dispose의 위치 저장)에도
  /// 오는데, 그때는 Flutter가 화면을 짓는 중이라 바로 setState하면 오류가 난다 (가상 폰 기록, 2026-12-15).
  void _onRecentChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _recent = widget.store.recent);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// 저장된 목록을 다시 읽고, 파일이 아직 열리는지 뒤에서 확인한다.
  /// 재생 화면에서 돌아올 때마다 부른다 — 마지막 위치·순서가 바뀌었으므로.
  void _reload() {
    setState(() => _recent = widget.store.recent);
    _checkFiles();
  }

  Future<void> _checkFiles() async {
    final List<String> uris = [for (final RecentVideo v in _recent) v.uri];
    if (uris.isEmpty) return;
    final List<bool> ok;
    try {
      ok = await _files.canOpenAll(uris);
    } on Object {
      return; // 확인을 못 하면 흐리게 하지 않는다 (누르면 그때 알려 준다)
    }
    if (!mounted) return;
    setState(() {
      _missing = {
        for (int i = 0; i < uris.length; i++)
          if (!ok[i]) uris[i],
      };
    });
  }

  Future<void> _openVideo() async {
    final PickedFile? picked;
    try {
      picked = await _files.pickVideo();
    } on PlatformException catch (e) {
      _tell(e.message ?? '파일 고르기 창을 열 수 없습니다');
      return;
    } on UnsupportedError catch (e) {
      _tell('${e.message}');
      return;
    }
    if (picked == null) return; // 그냥 닫음
    // 전에 본 영상을 다시 고른 경우에도 마지막 위치부터 이어 본다 (S1 [+ 영상 열기]).
    // 같은 파일이 다른 주소로 왔을 수 있어 먼저 목록·저장값을 새 주소로 맞춘다.
    await widget.store.markPicked(picked.uri, picked.name, picked.size);
    if (!mounted) return;
    await _play(uri: picked.uri, title: picked.name);
  }

  /// 카드 누르기 → 마지막 위치부터 (F2-3).
  Future<void> _openRecent(RecentVideo v) async {
    if (_missing.contains(v.uri)) {
      _tell('파일을 찾을 수 없습니다.\n지워졌거나 다른 곳으로 옮겨졌습니다.');
      return;
    }
    await _play(uri: v.uri, title: v.name);
  }

  Future<void> _play({required String uri, required String title}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerScreen(
          uri: uri,
          title: title,
          store: widget.store,
          // 개발용 시험 영상은 목록에서 다시 열어도 시험용 자막을 붙인다.
          useSampleSubtitle: uri == kSampleVideoUrl,
        ),
      ),
    );
    if (mounted) _reload();
  }

  /// ⚙ 설정 (S3). 돌아오면 목록·카드 글자를 다시 읽는다 (최근 목록 비우기·영상별 값 지우기).
  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(store: widget.store),
      ),
    );
    if (mounted) _reload();
  }

  /// 카드 길게 누르기 → [목록에서 지우기] (F2-4). 폰의 영상 파일은 안 지운다.
  Future<void> _askRemove(RecentVideo v) async {
    final bool? remove = await showModalBottomSheet<bool>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
              child: Text(
                v.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.playlist_remove),
              title: const Text('목록에서 지우기'),
              subtitle: const Text('폰에 있는 영상 파일은 지우지 않습니다'),
              onTap: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ),
    );
    if (remove != true) return;
    await widget.store.removeRecent(v.uri);
    if (mounted) _reload();
  }

  /// 개발용: 인터넷 시험 영상 + 시험용 자막. 가상 폰에는 영상 파일이 없어서 둔다.
  /// 정식(release) 빌드에는 안 보인다.
  void _openSample() =>
      _play(uri: kSampleVideoUrl, title: 'sintel_trailer-480p.mp4');

  void _tell(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('LangStudyTool'),
        actions: [
          // ⚙ 설정 (S1 → S3)
          TextButton.icon(
            onPressed: _openSettings,
            icon: const Icon(Icons.settings),
            label: const Text('설정'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _recent.isEmpty ? _buildEmpty() : _buildList(),
    );
  }

  Widget _openButton() => FilledButton.icon(
    onPressed: _openVideo,
    style: FilledButton.styleFrom(minimumSize: const Size(200, 56)),
    icon: const Icon(Icons.add),
    label: const Text('영상 열기', style: TextStyle(fontSize: 18)),
  );

  Widget _sampleButton() =>
      TextButton(onPressed: _openSample, child: const Text('개발용: 시험 영상 (인터넷)'));

  /// 목록이 비어 있을 때: 가운데 안내 + [영상 열기] (S1).
  Widget _buildEmpty() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('영상을 열어 공부를 시작하세요', style: TextStyle(fontSize: 18)),
          const SizedBox(height: 24),
          _openButton(),
          if (kDebugMode) ...[const SizedBox(height: 32), _sampleButton()],
        ],
      ),
    ),
  );

  /// 목록이 있을 때: 맨 위 [+ 영상 열기], 그 아래 "최근 본 영상" 카드들 (S1).
  Widget _buildList() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
    children: [
      Align(alignment: Alignment.centerLeft, child: _openButton()),
      const SizedBox(height: 24),
      const Text(
        '최근 본 영상',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      for (final RecentVideo v in _recent)
        _RecentCard(
          video: v,
          subtitleName: widget.store.video(v.uri).subtitleName,
          embeddedSubtitle: widget.store.video(v.uri).embeddedTrackId != null,
          missing: _missing.contains(v.uri),
          onTap: () => _openRecent(v),
          onLongPress: () => _askRemove(v),
        ),
      if (kDebugMode) ...[const SizedBox(height: 16), _sampleButton()],
    ],
  );
}

/// 최근 본 영상 카드 한 장 (S1).
/// 파일 이름 · 마지막 위치/전체 길이(0.1초) · 본 비율 막대 · 자막 형식 · 본 날짜.
class _RecentCard extends StatelessWidget {
  const _RecentCard({
    required this.video,
    required this.subtitleName,
    this.embeddedSubtitle = false,
    required this.missing,
    required this.onTap,
    required this.onLongPress,
  });

  final RecentVideo video;

  /// 이 영상에 고른 자막 파일 이름 (영상마다 저장한 값). 없으면 null.
  final String? subtitleName;

  /// 영상 안 자막(MKV)을 쓰는 영상 — 카드에 `자막 영상 안`.
  final bool embeddedSubtitle;

  /// 파일을 열 수 없으면 흐리게 + "파일을 찾을 수 없습니다".
  final bool missing;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final Duration total = video.duration;
    final String time = total > Duration.zero
        ? '${formatPlayTime(video.position, total: total)} / '
              '${formatPlayTime(total)}'
        : formatPlayTime(video.position);
    final String info = missing
        ? '파일을 찾을 수 없습니다'
        : '${embeddedSubtitle ? '자막 영상 안' : _subtitleLabel(subtitleName)} · ${_dateLabel(video.openedAt)}';
    return Opacity(
      opacity: missing ? 0.45 : 1,
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 6),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  video.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      time,
                      // 숫자 폭을 고르게 — 위치가 바뀌어도 글자가 흔들리지 않게 (UIUX 1장).
                      style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: video.progress,
                        minHeight: 4,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  info,
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// `자막 SMI` / `자막 없음` — 확장자로 형식을 보여 준다.
  static String _subtitleLabel(String? name) {
    if (name == null) return '자막 없음';
    final int dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return '자막 있음';
    return '자막 ${name.substring(dot + 1).toUpperCase()}';
  }

  /// `12월 8일`. 올해가 아니면 `2025년 12월 8일`.
  static String _dateLabel(DateTime d) {
    final String md = '${d.month}월 ${d.day}일';
    return d.year == DateTime.now().year ? md : '${d.year}년 $md';
  }
}
