import 'package:flutter/material.dart';

import '../data/ops.dart' show OpError;
import 'theme.dart';

/// Runs an action and shows a short message if it fails. Returns null on error.
Future<T?> guard<T>(BuildContext context, Future<T> Function() fn) async {
  try {
    return await fn();
  } catch (e) {
    if (context.mounted) toast(context, e is OpError ? e.message : 'Error: $e', error: true);
    return null;
  }
}

void toast(BuildContext context, String msg, {bool error = false}) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  m
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? C.red : C.dark,
      duration: Duration(seconds: error ? 4 : 2),
    ));
}

enum BtnKind { dark, accent, outline, danger }

class PBtn extends StatelessWidget {
  const PBtn(this.label, {super.key, this.onTap, this.icon, this.kind = BtnKind.dark, this.height = 56});

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final BtnKind kind;
  final double height;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.secondary;
    final (Color bg, Color fg) = switch (kind) {
      BtnKind.dark => (C.dark, Colors.white),
      BtnKind.accent => (accent, C.ink),
      BtnKind.outline => (Colors.white, C.ink),
      BtnKind.danger => (C.red, Colors.white),
    };
    return SizedBox(
      height: height,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledBackgroundColor: C.soft,
          disabledForegroundColor: C.muted,
          side: kind == BtnKind.outline ? const BorderSide(color: C.dark, width: 1.5) : null,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
            Flexible(child: Text(label, overflow: TextOverflow.ellipsis, maxLines: 1)),
          ],
        ),
      ),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.color = Colors.white});

  final Widget child;
  final EdgeInsets padding;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color == Colors.white ? C.line : color),
        ),
        child: child,
      );
}

/// Segmented chip row (areas, categories, periods).
class ChipBar extends StatelessWidget {
  const ChipBar({super.key, required this.labels, required this.selected, required this.onSelect});

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 44,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: labels.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final on = i == selected;
            return Material(
              color: on ? C.dark : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: on ? C.dark : C.line),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onSelect(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Center(
                    child: Text(labels[i],
                        style: TextStyle(
                            fontSize: 15, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: on ? Colors.white : C.ink)),
                  ),
                ),
              ),
            );
          },
        ),
      );
}

class Keypad extends StatelessWidget {
  const Keypad({
    super.key,
    required this.onKey,
    this.keys = const ['1', '2', '3', '4', '5', '6', '7', '8', '9', '00', '0', 'del'],
    this.keyHeight = 60,
  });

  final ValueChanged<String> onKey;
  final List<String> keys;
  final double keyHeight;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var r = 0; r < keys.length; r += 3) {
      rows.add(Row(
        children: [
          for (var c = r; c < r + 3 && c < keys.length; c++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Material(
                  color: C.soft,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => onKey(keys[c]),
                    child: SizedBox(
                      height: keyHeight,
                      child: Center(
                        child: keys[c] == 'del'
                            ? const Icon(Icons.backspace_outlined, semanticLabel: 'Delete')
                            : Text(keys[c], style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ));
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }
}

class QtyStepper extends StatelessWidget {
  const QtyStepper({super.key, required this.value, required this.onChanged, this.min = 0});

  final int value;
  final int min;
  final ValueChanged<int> onChanged;

  Widget _b(IconData icon, String label, VoidCallback? f) => SizedBox(
        width: 40,
        height: 40,
        child: IconButton(
          onPressed: f,
          tooltip: label,
          icon: Icon(icon, size: 18),
          style: IconButton.styleFrom(
            side: const BorderSide(color: C.line),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _b(Icons.remove, 'Less', value > min ? () => onChanged(value - 1) : null),
          SizedBox(
            width: 32,
            child: Text('$value', textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          _b(Icons.add, 'More', () => onChanged(value + 1)),
        ],
      );
}

class Stat extends StatelessWidget {
  const Stat(this.label, this.value, {super.key, this.dark = false, this.valueColor});

  final String label;
  final String value;
  final bool dark;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) => Panel(
        color: dark ? C.dark : Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 13, color: dark ? C.faint : C.muted)),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value,
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: valueColor ?? (dark ? Theme.of(context).colorScheme.secondary : C.ink))),
            ),
          ],
        ),
      );
}

// ---------- dialogs ----------
class FSpec {
  const FSpec(this.key, this.label, {this.initial = '', this.kind = 'text', this.options = const {}});

  final String key;
  final String label;
  final String initial;

  /// text | number | pin | choice
  final String kind;

  /// value -> label (for choice)
  final Map<String, String> options;
}

Future<Map<String, String>?> formDialog(BuildContext context, String title, List<FSpec> specs) =>
    showDialog<Map<String, String>>(context: context, builder: (_) => _FormDialog(title: title, specs: specs));

class _FormDialog extends StatefulWidget {
  const _FormDialog({required this.title, required this.specs});
  final String title;
  final List<FSpec> specs;

  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  final _c = <String, TextEditingController>{};
  final _choice = <String, String>{};

  @override
  void initState() {
    super.initState();
    for (final s in widget.specs) {
      if (s.kind == 'choice') {
        _choice[s.key] = s.options.containsKey(s.initial) ? s.initial : (s.options.keys.isEmpty ? '' : s.options.keys.first);
      } else {
        _c[s.key] = TextEditingController(text: s.initial);
      }
    }
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    Navigator.of(context).pop({
      for (final e in _c.entries) e.key: e.value.text.trim(),
      ..._choice,
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final s in widget.specs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: s.kind == 'choice'
                        ? DropdownButtonFormField<String>(
                            value: _choice[s.key]!.isEmpty ? null : _choice[s.key],
                            decoration: InputDecoration(labelText: s.label),
                            items: [
                              for (final o in s.options.entries) DropdownMenuItem(value: o.key, child: Text(o.value)),
                            ],
                            onChanged: (v) => setState(() => _choice[s.key] = v ?? ''),
                          )
                        : TextField(
                            controller: _c[s.key],
                            autofocus: s == widget.specs.first,
                            keyboardType: s.kind == 'text' ? TextInputType.text : TextInputType.number,
                            obscureText: s.kind == 'pin',
                            maxLength: s.kind == 'pin' ? 6 : null,
                            decoration: InputDecoration(labelText: s.label, counterText: ''),
                            onSubmitted: (_) => _save(),
                          ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          FilledButton(onPressed: _save, child: const Text('Save')),
        ],
      );
}

Future<bool> confirmDialog(BuildContext context, String title, {String? message, String ok = 'OK', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Cancel')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: C.red) : null,
          onPressed: () => Navigator.of(c).pop(true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r == true;
}

Widget sectionTitle(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(t, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
    );
