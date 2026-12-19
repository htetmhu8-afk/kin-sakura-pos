import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/money.dart';
import '../data/ops.dart' show asStr;
import '../state/store.dart';
import 'theme.dart';
import 'widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  String _pin = '';
  bool _busy = false;
  Timer? _clock;
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _focus.dispose();
    super.dispose();
  }

  void _key(String k) {
    if (_busy) return;
    setState(() {
      if (k == 'del') {
        if (_pin.isNotEmpty) _pin = _pin.substring(0, _pin.length - 1);
      } else if (k == 'C') {
        _pin = '';
      } else if (_pin.length < 6) {
        _pin += k;
      }
    });
  }

  Future<void> _submit() async {
    if (_pin.length < 4 || _busy) return;
    setState(() => _busy = true);
    final pin = _pin;
    await guard(context, () => StoreScope.read(context).login(pin));
    if (mounted) {
      setState(() {
        _busy = false;
        _pin = '';
      });
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.numpadEnter) {
      _submit();
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.backspace) {
      _key('del');
      return KeyEventResult.handled;
    }
    final ch = e.character;
    if (ch != null && RegExp(r'^\d$').hasMatch(ch)) {
      _key(ch);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final n = DateTime.now();
    final accent = Theme.of(context).colorScheme.secondary;
    final wide = MediaQuery.sizeOf(context).width > 820;
    final left = Container(
      color: C.dark,
      padding: const EdgeInsets.all(40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(asStr(s.settings['shopName']),
              style: TextStyle(color: accent, fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          Text('${two(n.hour)}:${two(n.minute)}',
              style: const TextStyle(color: Colors.white, fontSize: 64, fontWeight: FontWeight.w700)),
          Text(ymd(n), style: const TextStyle(color: C.faint, fontSize: 18)),
          if (!s.online) ...[
            const SizedBox(height: 24),
            const Text('Main device not reachable', style: TextStyle(color: Color(0xFFFF8A80))),
          ],
        ],
      ),
    );
    final right = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Enter PIN', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 6; i++)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 7),
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < _pin.length ? C.dark : Colors.transparent,
                      border: Border.all(color: i < 4 || i < _pin.length ? C.dark : C.line, width: 2),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Keypad(onKey: _key, keys: const ['1', '2', '3', '4', '5', '6', '7', '8', '9', 'C', '0', 'del'], keyHeight: 64),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: PBtn('OK', kind: BtnKind.accent, height: 60, onTap: _pin.length >= 4 && !_busy ? _submit : null),
            ),
          ],
        ),
      ),
    );
    return Scaffold(
      body: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: wide
            ? Row(children: [SizedBox(width: 420, child: left), Expanded(child: right)])
            : SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: right)),
      ),
    );
  }
}
