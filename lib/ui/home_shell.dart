import 'package:flutter/material.dart';

import '../data/ops.dart' show asStr;
import '../state/store.dart';
import 'admin/admin_screen.dart';
import 'orders_screen.dart';
import 'tables_screen.dart';
import 'theme.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final accent = Theme.of(context).colorScheme.secondary;
    final tabs = <({IconData icon, String label, Widget page})>[
      (icon: Icons.grid_view_rounded, label: 'Tables', page: const TablesScreen()),
      if (s.canPay) (icon: Icons.receipt_long_outlined, label: 'Today', page: const OrdersScreen()),
      if (s.isAdmin) (icon: Icons.tune, label: 'Admin', page: const AdminScreen()),
    ];
    if (_tab >= tabs.length) _tab = 0;

    Widget railItem(int i) {
      final on = i == _tab;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Material(
          color: on ? accent : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _tab = i),
            child: SizedBox(
              width: 68,
              height: 64,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(tabs[i].icon, color: on ? C.ink : C.faint, size: 24),
                  const SizedBox(height: 4),
                  Text(tabs[i].label,
                      style: TextStyle(fontSize: 11, color: on ? C.ink : C.faint, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final name = asStr(s.me?['name']);
    return Scaffold(
      body: Row(
        children: [
          Container(
            width: 88,
            color: C.dark,
            child: SafeArea(
              right: false,
              child: Column(
                children: [
                  const SizedBox(height: 16),
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(14)),
                    alignment: Alignment.center,
                    child: const Text('POS', style: TextStyle(fontWeight: FontWeight.w800, color: C.ink)),
                  ),
                  const SizedBox(height: 20),
                  for (var i = 0; i < tabs.length; i++) railItem(i),
                  const Spacer(),
                  Tooltip(
                    message: 'Log out',
                    child: InkWell(
                      onTap: () {
                        Navigator.of(context).popUntil((r) => r.isFirst);
                        s.logout();
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        width: 68,
                        height: 72,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: const Color(0xFF3A3A3D),
                              child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                            ),
                            const SizedBox(height: 4),
                            const Icon(Icons.logout, size: 16, color: C.faint),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                if (!s.online)
                  const _Banner('Main device not reachable — retrying…', C.red, Colors.white),
                if (s.isMain && s.serverError != null) _Banner(s.serverError!, C.amberBg, C.amber),
                Expanded(child: SafeArea(left: false, child: tabs[_tab].page)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner(this.text, this.bg, this.fg);
  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: bg,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
      );
}
