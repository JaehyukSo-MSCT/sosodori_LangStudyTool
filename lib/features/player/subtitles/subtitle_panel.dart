import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'subtitle_settings.dart';

/// S2-a 자막 판 (SCREENS S2-a, UIUX 3장).
///
/// - 아래에서 올라오는 판. 높이는 화면 절반 이하 — 위쪽 영상과 자막이 보인다.
/// - 판이 열려도 영상은 계속 재생된다 (F6-6). 판 안의 변경은 **바로 적용** (저장 버튼 없음).
/// - 판은 값을 직접 갖지 않는다: 누를 때마다 [onChanged]로 재생 화면에 새 값을 알리고,
///   재생 화면이 가진 값([settings])을 다시 받아 그린다 — 값이 한 곳에만 있게.
Future<void> showSubtitlePanel({
  required BuildContext context,
  required ValueGetter<SubtitleSettings> settings,
  required ValueChanged<SubtitleSettings> onChanged,
  required ValueGetter<String?> fileName,
  required Future<void> Function() onPickFile,
  required Future<void> Function() onFindInFolder,
}) {
  final double maxHeight = MediaQuery.sizeOf(context).height / 2;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xFF202020),
    // 판 바깥을 살짝만 어둡게 — 자막을 맞추는 동안 영상·자막이 잘 보여야 한다.
    barrierColor: Colors.black26,
    isScrollControlled: true,
    constraints: BoxConstraints(maxHeight: maxHeight),
    builder: (context) => StatefulBuilder(
      builder: (context, setSheetState) {
        void change(SubtitleSettings next) {
          HapticFeedback.lightImpact();
          onChanged(next);
          setSheetState(() {});
        }

        // 파일 고르기 창을 닫고 돌아오면 판을 새 파일 이름·언어로 다시 그린다.
        Future<void> pickFile() async {
          await onPickFile();
          if (context.mounted) setSheetState(() {});
        }

        // 폴더를 허락하고 같은 이름 자막을 찾은 뒤에도 판을 새로 그린다 (F5-2).
        Future<void> findInFolder() async {
          await onFindInFolder();
          if (context.mounted) setSheetState(() {});
        }

        return _SubtitlePanel(
          settings: settings(),
          fileName: fileName(),
          onChanged: change,
          onPickFile: pickFile,
          onFindInFolder: findInFolder,
        );
      },
    ),
  );
}

class _SubtitlePanel extends StatelessWidget {
  const _SubtitlePanel({
    required this.settings,
    required this.fileName,
    required this.onChanged,
    required this.onPickFile,
    required this.onFindInFolder,
  });

  final SubtitleSettings settings;

  /// 지금 자막 파일 이름. 자막이 없으면 null.
  final String? fileName;
  final ValueChanged<SubtitleSettings> onChanged;
  final VoidCallback onPickFile;

  /// 폴더 한 번 허락 → 같은 이름 자막 찾기 (F5-2, D-020).
  final VoidCallback onFindInFolder;

  @override
  Widget build(BuildContext context) {
    final SubtitleSettings s = settings;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(
              child: Text(
                '자막',
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
            ),
            const SizedBox(height: 4),
            _Row(
              label: '자막',
              child: Row(
                children: [
                  Switch(
                    value: s.enabled,
                    onChanged: (v) => onChanged(s.withEnabled(v)),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    s.enabled ? '켜짐' : '꺼짐',
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ],
              ),
            ),
            _Row(
              label: '파일',
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      fileName ?? '없음',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // 폰 파일 고르기 창 (F5-3, D-018). 자막이 없으면 [고르기], 있으면 [바꾸기].
                  _ChoiceButton(
                    label: fileName == null ? '고르기' : '바꾸기',
                    selected: false,
                    onPressed: onPickFile,
                  ),
                ],
              ),
            ),
            // 자막이 없을 때만: 영상과 같은 이름의 자막을 폴더에서 찾기 (F5-2, D-020).
            // 폴더를 한 번 허락하면 그 폴더 안 영상은 다음부터 저절로 자막이 붙는다.
            if (fileName == null)
              _Row(
                label: '자동',
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '같은 이름 자막을 폴더에서 찾기',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _ChoiceButton(
                      label: '폴더 허락',
                      selected: false,
                      onPressed: onFindInFolder,
                    ),
                  ],
                ),
              ),
            if (s.hasLanguageChoice)
              _Row(
                label: '언어',
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (int i = 0; i < s.tracks.length; i++)
                      _ChoiceButton(
                        label: _languageName(s.tracks[i].label),
                        selected: i == s.trackIndex,
                        onPressed: () => onChanged(s.withTrackIndex(i)),
                      ),
                  ],
                ),
              ),
            _Row(
              label: '글자',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final SubtitleSize size in SubtitleSize.values)
                    _ChoiceButton(
                      label: size.label,
                      selected: size == s.size,
                      onPressed: () => onChanged(s.withSize(size)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            _SyncSection(settings: s, onChanged: onChanged),
          ],
        ),
      ),
    );
  }

  /// SMI STYLE 이름을 보기 좋게: Korean → 한국어. 모르는 이름은 그대로.
  static String _languageName(String label) {
    switch (label.toLowerCase()) {
      case 'korean':
      case 'krcc':
        return '한국어';
      case 'english':
      case 'encc':
        return 'English';
      default:
        return label.isEmpty ? '이름 없음' : label;
    }
  }
}

/// 싱크 부분 (F6): [−1] [−0.1]  값  [+0.1] [+1] / [직접 입력] [0으로].
class _SyncSection extends StatelessWidget {
  const _SyncSection({required this.settings, required this.onChanged});

  final SubtitleSettings settings;
  final ValueChanged<SubtitleSettings> onChanged;

  @override
  Widget build(BuildContext context) {
    final SubtitleSettings s = settings;
    const TextStyle hint = TextStyle(color: Colors.white54, fontSize: 13);
    Widget nudge(String label, int deltaMs) => _ChoiceButton(
      label: label,
      selected: false,
      onPressed: () => onChanged(s.nudged(Duration(milliseconds: deltaMs))),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          children: [
            Expanded(child: Divider(color: Colors.white24)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text('싱크', style: TextStyle(color: Colors.white70)),
            ),
            Expanded(child: Divider(color: Colors.white24)),
          ],
        ),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('− 자막 빠르게', style: hint),
            Text('자막 늦게 +', style: hint),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            nudge('−1', -1000),
            nudge('−0.1', -100),
            Text(
              formatSubtitleOffset(s.offset),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            nudge('+0.1', 100),
            nudge('+1', 1000),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _ChoiceButton(
              label: '직접 입력',
              selected: false,
              onPressed: () async {
                final Duration? typed = await _askOffset(context, s.offset);
                if (typed != null) onChanged(s.withOffset(typed));
              },
            ),
            const SizedBox(width: 12),
            _ChoiceButton(
              label: '0으로',
              selected: false,
              onPressed: s.offset == Duration.zero
                  ? null
                  : () => onChanged(s.withOffset(Duration.zero)),
            ),
          ],
        ),
      ],
    );
  }

  /// 숫자 자판으로 `-2.3` 같이 입력 (F6-2). 취소하면 null.
  static Future<Duration?> _askOffset(BuildContext context, Duration current) {
    final double seconds = current.inMilliseconds / 1000;
    final TextEditingController text = TextEditingController(
      text: current == Duration.zero ? '' : seconds.toStringAsFixed(1),
    );
    String? error;
    return showDialog<Duration>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          void submit() {
            final Duration? value = parseSubtitleOffset(text.text);
            if (value == null) {
              setDialogState(() => error = '숫자로 적어 주세요 (예: -2.3)');
              return;
            }
            Navigator.of(context).pop(value);
          }

          return AlertDialog(
            title: const Text('자막 싱크 (초)'),
            content: TextField(
              controller: text,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                signed: true,
                decimal: true,
              ),
              decoration: InputDecoration(
                hintText: '예: -2.3 (− 자막 빠르게, + 자막 늦게)',
                errorText: error,
              ),
              onSubmitted: (_) => submit(),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('취소'),
              ),
              TextButton(onPressed: submit, child: const Text('확인')),
            ],
          );
        },
      ),
    ).whenComplete(text.dispose);
  }
}

/// 판 한 줄: 왼쪽 이름 + 오른쪽 내용.
class _Row extends StatelessWidget {
  const _Row({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 15),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// 판 안의 버튼. 고른 것은 강조색(노랑)으로 채운다 (UIUX 8장, D-013). 48dp 이상 (UIUX 2장).
/// [onPressed]가 없으면 흐리게(누를 수 없음).
class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    required this.label,
    required this.selected,
    this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.primary;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        backgroundColor: selected ? accent : null,
        foregroundColor: selected ? Colors.black : Colors.white,
        disabledForegroundColor: Colors.white30,
        side: BorderSide(
          color: selected
              ? accent
              : (onPressed == null ? Colors.white12 : Colors.white38),
        ),
      ),
      child: Text(label, style: const TextStyle(fontSize: 15)),
    );
  }
}
