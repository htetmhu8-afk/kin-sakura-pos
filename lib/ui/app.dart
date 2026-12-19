import 'package:flutter/material.dart';

import '../state/store.dart';
import 'home_shell.dart';
import 'login_screen.dart';
import 'setup_screen.dart';
import 'theme.dart';
import 'widgets.dart';

class PosApp extends StatelessWidget {
  const PosApp({super.key, required this.store});

  final Store store;

  @override
  Widget build(BuildContext context) => StoreScope(
        store: store,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => MaterialApp(
            title: 'Café POS',
            debugShowCheckedModeBanner: false,
            theme: buildTheme(store.accent),
            home: const RootGate(),
          ),
        ),
      );
}

class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    if (s.needsSetup) return const SetupScreen();
    if (!s.ready) {
      if (s.booting || s.bootError == null) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return _BootError(message: s.bootError!);
    }
    if (s.me == null) return const LoginScreen();
    return const HomeShell();
  }
}

class _BootError extends StatelessWidget {
  const _BootError({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.read(context);
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Panel(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.wifi_off, size: 48, color: C.red),
                const SizedBox(height: 16),
                Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
                const SizedBox(height: 24),
                Row(
                  children: [
                    if (!s.isMain)
                      Expanded(
                        child: PBtn('Change main device', kind: BtnKind.outline, onTap: () async {
                          if (await confirmDialog(context, 'Pair with another main device?')) await s.unpair();
                        }),
                      ),
                    if (!s.isMain) const SizedBox(width: 12),
                    Expanded(child: PBtn('Retry', onTap: s.boot)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
