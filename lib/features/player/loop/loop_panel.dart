import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../common/time_format.dart';
import 'ab_loop.dart';

/// S2-b 구간 반복 판 (SCREENS S2-b, UIUX 3장). [A-B] 버튼을 길게 눌러 연다.
///
/// - 아래에서 올라오는 판, 높이는 화면 절반 이하. 판이 열려도 영상은 계속 재생된다.
/// - 자막 판과 같은 방식: 판은 값을 갖지 않고, 바꿀 때마다 [onChanged]로 재생 화면에 새 값을
///   알리고 [loop]로 다시 받아 그린다 — 값이 한 곳에만 있게.
/// - 잘못된 값(B가 A보다 앞 등)은 판 안에 글자로 알리고 바꾸지 않는다 (F7-5).
Future<void> showLoopPanel({
  required BuildContext context,
  required ValueGetter<AbLoop> loop,
  required ValueGetter<Duration> position,
  required ValueGetter<Duration> duration,
  required ValueChanged<AbLoop> onChanged,
}) {
  final double maxHeight = MediaQuery.sizeOf(context).height / 2;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xFF202020),
    barrierColor: Colors.black26,
    isScrollControlled: true,
    constraints: BoxConstraints(maxHeight: maxHeight),
    builder: (context) => _LoopPanelHost(
      loop: loop,
      position: position,
      duration: duration,
      onChanged: onChanged,
    ),
  );
}

/// 판을 0.3초마다 다시 그린다 — 판이 열린 채 반복이 돌면 "2 / 5회"와 반복 끝(꺼짐)이
/// 재생 화면에서 바뀌므로, 판도 따라 바뀌어야 한다.
class _LoopPanelHost extends StatefulWidget {
  const _LoopPanelHost({
    required this.loop,
    required this.position,
    required this.duration,
    required this.onChanged,
  });

  final ValueGetter<AbLoop> loop;
  final ValueGetter<Duration> position;
  final ValueGetter<Duration> duration;
  final ValueChanged<AbLoop> onChanged;

  @override
  State<_LoopPanelHost> createState() => _LoopPanelHostState();
}

class _LoopPanelHostState extends State<_LoopPanelHost> {
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 300), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// [next]가 [LoopError]면 알리고, [AbLoop]면 적용한다.
  void _apply(Object next) {
    HapticFeedback.lightImpact();
    if (next is LoopError) {
      setState(() => _error = next.message);
      return;
    }
    widget.onChanged(next as AbLoop);
    setState(() => _error = null);
  }

  @override
  Widget build(BuildContext context) => _LoopPanel(
    loop: widget.loop(),
    total: widget.duration(),
    error: _error,
    onApply: _apply,
    position: widget.position,
  );
}

class _LoopPanel extends StatelessWidget {
  const _LoopPanel({
    required this.loop,
    required this.total,
    required this.error,
    required this.onApply,
    required this.position,
  });

  final AbLoop loop;
  final Duration total;
  final String? error;
  final ValueChanged<Object> onApply;
  final ValueGetter<Duration> position;

  @override
  Widget build(BuildContext context) {
    final AbLoop l = loop;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(
              child: Text(
                '구간 반복',
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
            ),
            const SizedBox(height: 4),
            _PointRow(
              label: 'A 시작',
              value: l.a,
              total: total,
              onSet: (v) => onApply(l.withA(v, duration: total)),
              onNow: () => onApply(l.withA(position(), duration: total)),
            ),
            _PointRow(
              label: 'B 끝',
              value: l.b,
              total: total,
              onSet: (v) => onApply(l.withB(v, duration: total)),
              onNow: () => onApply(l.withB(position(), duration: total)),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.orangeAccent,
                    fontSize: 15,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                const SizedBox(
                  width: 52,
                  child: Text(
                    '반복',
                    style: TextStyle(color: Colors.white70, fontSize: 15),
                  ),
                ),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final LoopCount c in LoopCount.values)
                        _ChoiceButton(
                          label: c.label,
                          selected: c == l.count,
                          onPressed: () => onApply(l.withCount(c)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (l.enabled)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  l.progressLabel,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _ChoiceButton(
                    label: l.enabled ? '반복 끄기' : '반복 켜기',
                    selected: l.enabled,
                    // A·B가 다 있어야 켤 수 있다.
                    onPressed: l.isComplete
                        ? () => onApply(l.enabled ? l.stopped() : l.started())
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                _ChoiceButton(
                  label: '지우기',
                  selected: false,
                  onPressed: l.hasA ? () => onApply(l.cleared()) : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A 또는 B 한 지점: 이름 · 시간(누르면 직접 입력) · [지금 위치로] / [−1][−0.1][+0.1][+1].
class _PointRow extends StatelessWidget {
  const _PointRow({
    required this.label,
    required this.value,
    required this.total,
    required this.onSet,
    required this.onNow,
  });

  final String label;
  final Duration? value;
  final Duration total;
  final ValueChanged<Duration> onSet;
  final VoidCallback onNow;

  @override
  Widget build(BuildContext context) {
    final Duration? v = value;
    Widget nudge(String text, int deltaMs) => _ChoiceButton(
      label: text,
      selected: false,
      onPressed: v == null
          ? null
          : () => onSet(v + Duration(milliseconds: deltaMs)),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 52,
                child: Text(
                  label,
                  style: const TextStyle(color: Colors.white70, fontSize: 15),
                ),
              ),
              // 시간 숫자: 누르면 직접 입력 (F7-3).
              TextButton(
                onPressed: () async {
                  final Duration? typed = await _askTime(context, label, v);
                  if (typed != null) onSet(typed);
                },
                child: Text(
                  v == null ? '— 입력 —' : formatPlayTime(v, total: total),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const Spacer(),
              _ChoiceButton(label: '지금 위치로', selected: false, onPressed: onNow),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              nudge('−1', -1000),
              nudge('−0.1', -100),
              nudge('+0.1', 100),
              nudge('+1', 1000),
            ],
          ),
        ],
      ),
    );
  }

  /// 시간 직접 입력 (F7-3). `00:12:03.5`나 숫자만(`12035`) 받는다 — 아래에 읽은 값을 바로 보여 준다.
  Future<Duration?> _askTime(
    BuildContext context,
    String label,
    Duration? current,
  ) {
    return showDialog<Duration>(
      context: context,
      builder: (context) =>
          _TimeInputDialog(label: label, current: current, total: total),
    );
  }
}

/// 시간 직접 입력 창. 입력칸(TextEditingController)을 이 위젯이 갖고 있다가,
/// 창이 **완전히 사라진 뒤**(dispose) 정리한다 — 닫히는 동안 먼저 정리하면 앱이 멈춘다.
class _TimeInputDialog extends StatefulWidget {
  const _TimeInputDialog({
    required this.label,
    required this.current,
    required this.total,
  });

  final String label;
  final Duration? current;
  final Duration total;

  @override
  State<_TimeInputDialog> createState() => _TimeInputDialogState();
}

class _TimeInputDialogState extends State<_TimeInputDialog> {
  late final TextEditingController _text = TextEditingController(
    text: widget.current == null
        ? ''
        : formatPlayTime(widget.current!, total: widget.total),
  );
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final Duration? value = parsePlayTime(_text.text);
    if (value == null) {
      setState(() => _error = '예: 00:12:03.5 또는 12035');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final Duration? preview = parsePlayTime(_text.text);
    return AlertDialog(
      title: Text('${widget.label} 시간'),
      content: TextField(
        controller: _text,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          hintText: '00:12:03.5 (숫자만 12035도 됨)',
          helperText: preview == null
              ? null
              : '= ${formatPlayTime(preview, total: widget.total)}',
          errorText: _error,
        ),
        onChanged: (_) => setState(() => _error = null),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('취소'),
        ),
        TextButton(onPressed: _submit, child: const Text('확인')),
      ],
    );
  }
}

/// 판 안의 버튼. 고른 것은 강조색(노랑)으로 채운다 (UIUX 8장). 48dp 이상 (UIUX 2장).
/// [onPressed]가 없으면 흐리게(누를 수 없음). 자막 판의 같은 버튼과 모양을 맞췄다.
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
