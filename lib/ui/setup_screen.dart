import 'package:flutter/material.dart';

import '../state/store.dart';
import 'theme.dart';
import 'widgets.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  int _mode = 0; // 0 choose, 1 main, 2 tablet
  bool _busy = false;
  bool _sample = true;
  final _shop = TextEditingController();
  final _admin = TextEditingController(text: 'Admin');
  final _pin = TextEditingController();
  final _pin2 = TextEditingController();
  final _host = TextEditingController();
  final _code = TextEditingController();

  @override
  void dispose() {
    for (final c in [_shop, _admin, _pin, _pin2, _host, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _startMain() async {
    if (_pin.text != _pin2.text) {
      toast(context, 'PINs do not match', error: true);
      return;
    }
    setState(() => _busy = true);
    await guard(
        context,
        () => StoreScope.read(context).setupMain(
            shopName: _shop.text, adminName: _admin.text, pin: _pin.text.trim(), sample: _sample));
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _connect() async {
    setState(() => _busy = true);
    await guard(context, () => StoreScope.read(context).setupClient(_host.text, _code.text));
    if (mounted) setState(() => _busy = false);
  }

  Widget _option(IconData icon, String title, String sub, int mode) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: C.line)),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => setState(() => _mode = mode),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Icon(icon, size: 36),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      Text(sub, style: const TextStyle(color: C.muted)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (_mode == 0) {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Set up this device', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
          const SizedBox(height: 20),
          _option(Icons.computer, 'Main device', 'Windows PC · keeps all data', 1),
          const SizedBox(height: 12),
          _option(Icons.tablet_android, 'Tablet', 'Connects to the main device', 2),
        ],
      );
    } else if (_mode == 1) {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Main device', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
          const SizedBox(height: 20),
          TextField(controller: _shop, decoration: const InputDecoration(labelText: 'Shop name')),
          const SizedBox(height: 12),
          TextField(controller: _admin, decoration: const InputDecoration(labelText: 'Admin name')),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _pin,
                obscureText: true,
                maxLength: 6,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Admin PIN (4–6 digits)', counterText: ''),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _pin2,
                obscureText: true,
                maxLength: 6,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Repeat PIN', counterText: ''),
              ),
            ),
          ]),
          CheckboxListTile(
            value: _sample,
            onChanged: (v) => setState(() => _sample = v ?? false),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('Add sample menu and tables'),
          ),
          const SizedBox(height: 8),
          PBtn('Start', kind: BtnKind.accent, onTap: _busy ? null : _startMain),
        ],
      );
    } else {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Connect tablet', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text('Main device › Admin › Devices', style: TextStyle(color: C.muted)),
          const SizedBox(height: 20),
          TextField(
            controller: _host,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(labelText: 'Main device address', hintText: '192.168.1.10'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: const InputDecoration(labelText: 'Pairing code', counterText: ''),
          ),
          const SizedBox(height: 16),
          PBtn('Connect', kind: BtnKind.accent, onTap: _busy ? null : _connect),
        ],
      );
    }
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_mode != 0)
                  TextButton.icon(
                    onPressed: _busy ? null : () => setState(() => _mode = 0),
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Back'),
                  ),
                Panel(padding: const EdgeInsets.all(28), child: body),
                if (_busy) const Padding(padding: EdgeInsets.only(top: 16), child: LinearProgressIndicator()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
