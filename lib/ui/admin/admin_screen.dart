import 'package:flutter/material.dart';

import '../../core/money.dart';
import '../../data/ops.dart' show asInt, asNum, asStr, cashMethod;
import '../../state/store.dart';
import '../theme.dart';
import '../widgets.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  int _sec = 0;

  static const _sections = <({IconData icon, String label})>[
    (icon: Icons.storefront_outlined, label: 'Shop'),
    (icon: Icons.restaurant_menu, label: 'Menu'),
    (icon: Icons.table_restaurant_outlined, label: 'Tables'),
    (icon: Icons.badge_outlined, label: 'Staff'),
    (icon: Icons.payments_outlined, label: 'Payments & tax'),
    (icon: Icons.print_outlined, label: 'Printers'),
    (icon: Icons.devices_outlined, label: 'Devices'),
    (icon: Icons.backup_outlined, label: 'Backup'),
  ];

  @override
  Widget build(BuildContext context) {
    final page = switch (_sec) {
      0 => const _ShopSection(),
      1 => const _MenuSection(),
      2 => const _TablesSection(),
      3 => const _StaffSection(),
      4 => const _PaymentSection(),
      5 => const _PrinterSection(),
      6 => const _DevicesSection(),
      _ => const _BackupSection(),
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: 230,
          decoration: const BoxDecoration(color: Colors.white, border: Border(right: BorderSide(color: C.line))),
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 12, 8, 16),
                child: Text('Admin', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
              ),
              for (var i = 0; i < _sections.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: ListTile(
                    selected: i == _sec,
                    selectedTileColor: C.sel,
                    selectedColor: C.ink,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    leading: Icon(_sections[i].icon),
                    title: Text(_sections[i].label, style: const TextStyle(fontWeight: FontWeight.w600)),
                    onTap: () => setState(() => _sec = i),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 0),
            child: KeyedSubtree(key: ValueKey(_sec), child: page),
          ),
        ),
      ],
    );
  }
}

Future<void> _save(BuildContext context, Map<String, dynamic> patch) async {
  final r = await guard(context, () => StoreScope.read(context).run('saveSettings', {'settings': patch}));
  if (r != null && context.mounted) toast(context, 'Saved');
}

Widget _field(TextEditingController c, String label, {bool number = false, String? hint}) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: c,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(labelText: label, hintText: hint),
      ),
    );

Widget _scroll(List<Widget> children) => ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ),
      ],
    );

// ---------------- Shop ----------------
class _ShopSection extends StatefulWidget {
  const _ShopSection();
  @override
  State<_ShopSection> createState() => _ShopSectionState();
}

class _ShopSectionState extends State<_ShopSection> {
  late final Map<String, dynamic> _s = StoreScope.read(context).settings;
  late final _name = TextEditingController(text: asStr(_s['shopName']));
  late final _addr = TextEditingController(text: asStr(_s['address']));
  late final _phone = TextEditingController(text: asStr(_s['phone']));
  late final _footer = TextEditingController(text: asStr(_s['receiptFooter']));
  late int _accent = asInt(_s['accent'], 0xFFF2B544);

  static const _swatches = [0xFFF2B544, 0xFFE8743B, 0xFF4CC38A, 0xFF5B8DEF, 0xFFE06C9F, 0xFFB9A4FF];

  @override
  void dispose() {
    for (final c in [_name, _addr, _phone, _footer]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _scroll([
        sectionTitle('Shop'),
        _field(_name, 'Shop name'),
        _field(_addr, 'Address'),
        _field(_phone, 'Phone'),
        _field(_footer, 'Receipt footer'),
        const Text('Accent colour', style: TextStyle(color: C.muted)),
        const SizedBox(height: 8),
        Wrap(spacing: 10, children: [
          for (final c in _swatches)
            InkWell(
              onTap: () => setState(() => _accent = c),
              borderRadius: BorderRadius.circular(24),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Color(c),
                  shape: BoxShape.circle,
                  border: Border.all(color: c == _accent ? C.dark : Colors.transparent, width: 3),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 24),
        Align(
          alignment: Alignment.centerLeft,
          child: PBtn('Save', kind: BtnKind.accent, onTap: () => _save(context, {
                'shopName': _name.text,
                'address': _addr.text,
                'phone': _phone.text,
                'receiptFooter': _footer.text,
                'accent': _accent,
              })),
        ),
      ]);
}

// ---------------- Menu ----------------
class _MenuSection extends StatefulWidget {
  const _MenuSection();
  @override
  State<_MenuSection> createState() => _MenuSectionState();
}

class _MenuSectionState extends State<_MenuSection> {
  int? _cat;

  Future<void> _editCat([Map<String, dynamic>? c]) async {
    final r = await formDialog(context, c == null ? 'New category' : 'Edit category', [
      FSpec('name', 'Name', initial: asStr(c?['name'])),
      FSpec('sort', 'Order', initial: '${asInt(c?['sort'])}', kind: 'number'),
    ]);
    if (r == null || !mounted) return;
    await guard(context,
        () => StoreScope.read(context).run('saveCategory', {'id': c?['id'], 'name': r['name'], 'sort': asInt(r['sort'])}));
  }

  Future<void> _editItem(List<Map<String, dynamic>> cats, [Map<String, dynamic>? it]) async {
    if (cats.isEmpty) {
      toast(context, 'Add a category first', error: true);
      return;
    }
    final r = await formDialog(context, it == null ? 'New item' : 'Edit item', [
      FSpec('name', 'Name', initial: asStr(it?['name'])),
      FSpec('price', 'Price (Ks)', initial: it == null ? '' : '${it['price']}', kind: 'number'),
      FSpec('cost', 'Cost per plate (Ks)', initial: it == null ? '' : '${it['cost']}', kind: 'number'),
      FSpec('cat', 'Category',
          kind: 'choice',
          initial: '${it?['category_id'] ?? _cat ?? cats.first['id']}',
          options: {for (final c in cats) '${c['id']}': asStr(c['name'])}),
      FSpec('sort', 'Order', initial: '${asInt(it?['sort'])}', kind: 'number'),
    ]);
    if (r == null || !mounted) return;
    await guard(
        context,
        () => StoreScope.read(context).run('saveItem', {
              'id': it?['id'],
              'name': r['name'],
              'price': r['price'],
              'cost': r['cost'],
              'categoryId': asInt(r['cat']),
              'sort': asInt(r['sort']),
            }));
  }

  Future<void> _delete(String op, Map<String, dynamic> x) async {
    if (!await confirmDialog(context, 'Delete ${x['name']}?', ok: 'Delete', danger: true)) return;
    if (!mounted) return;
    await guard(context, () => StoreScope.read(context).run(op, {'id': x['id']}));
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final cats = s.categories;
    if (_cat != null && !cats.any((c) => c['id'] == _cat)) _cat = null;
    _cat ??= cats.isEmpty ? null : asInt(cats.first['id']);
    final items = s.items.where((i) => i['category_id'] == _cat).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        sectionTitle('Menu'),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 260,
                child: Panel(
                  padding: const EdgeInsets.all(8),
                  child: Column(children: [
                    Expanded(
                      child: ListView(children: [
                        for (final c in cats)
                          ListTile(
                            selected: c['id'] == _cat,
                            selectedTileColor: C.sel,
                            selectedColor: C.ink,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            title: Text(asStr(c['name'])),
                            onTap: () => setState(() => _cat = asInt(c['id'])),
                            trailing: PopupMenuButton<String>(
                              tooltip: 'More',
                              onSelected: (v) => v == 'edit' ? _editCat(c) : _delete('deleteCategory', c),
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'edit', child: Text('Edit')),
                                PopupMenuItem(value: 'del', child: Text('Delete')),
                              ],
                            ),
                          ),
                      ]),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: SizedBox(
                        width: double.infinity,
                        child: PBtn('Category', icon: Icons.add, kind: BtnKind.outline, height: 48, onTap: _editCat),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Panel(
                  padding: const EdgeInsets.all(8),
                  child: Column(children: [
                    Expanded(
                      child: items.isEmpty
                          ? const Center(child: Text('No items', style: TextStyle(color: C.muted)))
                          : ListView.separated(
                              itemCount: items.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (_, i) {
                                final it = items[i];
                                final price = asInt(it['price']);
                                final cost = asInt(it['cost']);
                                final margin = price == 0 ? 0 : ((price - cost) / price * 100).round();
                                return ListTile(
                                  title: Text(asStr(it['name']), style: const TextStyle(fontWeight: FontWeight.w600)),
                                  subtitle: Text('Cost ${fmtKs(cost)} · Profit ${fmtKs(price - cost)} · $margin%',
                                      style: TextStyle(color: margin < 55 ? C.red : C.muted)),
                                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                    Text('${fmtKs(price)} Ks', style: const TextStyle(fontWeight: FontWeight.w700)),
                                    IconButton(
                                        tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: () => _editItem(cats, it)),
                                    IconButton(
                                        tooltip: 'Delete',
                                        icon: const Icon(Icons.delete_outline),
                                        onPressed: () => _delete('deleteItem', it)),
                                  ]),
                                );
                              },
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: PBtn('Item', icon: Icons.add, height: 48, onTap: () => _editItem(cats)),
                      ),
                    ),
                  ]),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

// ---------------- Tables ----------------
class _TablesSection extends StatelessWidget {
  const _TablesSection();

  Future<void> _edit(BuildContext context, [Map<String, dynamic>? t]) async {
    final r = await formDialog(context, t == null ? 'New table' : 'Edit table', [
      FSpec('name', 'Name', initial: asStr(t?['name'])),
      FSpec('area', 'Area', initial: asStr(t?['area'])),
      FSpec('seats', 'Seats', initial: '${t?['seats'] ?? 4}', kind: 'number'),
      FSpec('sort', 'Order', initial: '${asInt(t?['sort'])}', kind: 'number'),
    ]);
    if (r == null || !context.mounted) return;
    await guard(
        context,
        () => StoreScope.read(context).run('saveTable', {
              'id': t?['id'],
              'name': r['name'],
              'area': r['area'],
              'seats': asInt(r['seats'], 4),
              'sort': asInt(r['sort']),
            }));
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: sectionTitle('Tables')),
          PBtn('Table', icon: Icons.add, height: 48, onTap: () => _edit(context)),
        ]),
        Expanded(
          child: Panel(
            padding: const EdgeInsets.all(8),
            child: ListView.separated(
              itemCount: s.tables.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final t = s.tables[i];
                return ListTile(
                  title: Text(asStr(t['name']), style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${asStr(t['area']).isEmpty ? '—' : t['area']} · ${t['seats']} seats'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(context, t)),
                    IconButton(
                      tooltip: 'Delete',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        if (!await confirmDialog(context, 'Delete ${t['name']}?', ok: 'Delete', danger: true)) return;
                        if (!context.mounted) return;
                        await guard(context, () => s.run('deleteTable', {'id': t['id']}));
                      },
                    ),
                  ]),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

// ---------------- Staff ----------------
class _StaffSection extends StatelessWidget {
  const _StaffSection();

  static const _roles = {'admin': 'Admin', 'cashier': 'Cashier', 'waiter': 'Waiter'};

  Future<void> _edit(BuildContext context, [Map<String, dynamic>? p]) async {
    final r = await formDialog(context, p == null ? 'New staff' : 'Edit staff', [
      FSpec('name', 'Name', initial: asStr(p?['name'])),
      FSpec('role', 'Role', kind: 'choice', initial: asStr(p?['role']).isEmpty ? 'waiter' : asStr(p?['role']), options: _roles),
      FSpec('pin', p == null ? 'PIN (4–6 digits)' : 'New PIN (leave empty to keep)', kind: 'pin'),
    ]);
    if (r == null || !context.mounted) return;
    await guard(
        context,
        () => StoreScope.read(context).run('saveStaff', {
              'id': p?['id'],
              'name': r['name'],
              'role': r['role'],
              'pin': r['pin'],
            }));
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: sectionTitle('Staff')),
          PBtn('Staff', icon: Icons.add, height: 48, onTap: () => _edit(context)),
        ]),
        const Text('Admin: everything · Cashier: orders, payments, reprint · Waiter: orders only',
            style: TextStyle(color: C.muted)),
        const SizedBox(height: 12),
        Expanded(
          child: Panel(
            padding: const EdgeInsets.all(8),
            child: ListView.separated(
              itemCount: s.staff.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final p = s.staff[i];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: C.soft,
                    child: Text(asStr(p['name']).isEmpty ? '?' : asStr(p['name']).characters.first.toUpperCase()),
                  ),
                  title: Text(asStr(p['name']), style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(_roles[p['role']] ?? asStr(p['role'])),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(context, p)),
                    IconButton(
                      tooltip: 'Remove',
                      icon: const Icon(Icons.person_remove_outlined),
                      onPressed: () async {
                        if (!await confirmDialog(context, 'Remove ${p['name']}?', ok: 'Remove', danger: true)) return;
                        if (!context.mounted) return;
                        await guard(context, () => s.run('deleteStaff', {'id': p['id']}));
                      },
                    ),
                  ]),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

// ---------------- Payments & tax ----------------
class _PaymentSection extends StatefulWidget {
  const _PaymentSection();
  @override
  State<_PaymentSection> createState() => _PaymentSectionState();
}

class _PaymentSectionState extends State<_PaymentSection> {
  late final Map<String, dynamic> _s = StoreScope.read(context).settings;
  late final _service = TextEditingController(text: _fmtNum(_s['servicePct']));
  late final _tax = TextEditingController(text: _fmtNum(_s['taxPct']));
  late bool _svcTake = _s['serviceOnTakeaway'] == true;
  late int _round = asInt(_s['roundTo'], 1);
  late final List<String> _methods = ((_s['methods'] as List?) ?? const []).map((e) => e.toString()).toList();
  late final List<String> _notes = ((_s['quickNotes'] as List?) ?? const []).map((e) => e.toString()).toList();
  final _newMethod = TextEditingController();
  final _newNote = TextEditingController();

  static String _fmtNum(Object? v) {
    final n = asNum(v);
    return n == n.roundToDouble() ? '${n.round()}' : '$n';
  }

  @override
  void dispose() {
    for (final c in [_service, _tax, _newMethod, _newNote]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _chips(List<String> list, TextEditingController add, String hint, {String? locked}) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in list)
              InputChip(
                label: Text(m),
                onDeleted: m == locked ? null : () => setState(() => list.remove(m)),
              ),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: TextField(controller: add, decoration: InputDecoration(hintText: hint))),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Add',
              onPressed: () {
                final v = add.text.trim();
                if (v.isEmpty || list.contains(v)) return;
                setState(() {
                  list.add(v);
                  add.clear();
                });
              },
              icon: const Icon(Icons.add),
            ),
          ]),
        ],
      );

  @override
  Widget build(BuildContext context) => _scroll([
        sectionTitle('Payments & tax'),
        Row(children: [
          Expanded(child: _field(_service, 'Service charge %', number: true)),
          const SizedBox(width: 12),
          Expanded(child: _field(_tax, 'Tax %', number: true)),
        ]),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _svcTake,
          onChanged: (v) => setState(() => _svcTake = v),
          title: const Text('Service charge on takeaway'),
        ),
        Row(children: [
          const Expanded(child: Text('Round total to')),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 1, label: Text('1')),
              ButtonSegment(value: 50, label: Text('50')),
              ButtonSegment(value: 100, label: Text('100')),
            ],
            selected: {_round == 10 ? 1 : _round},
            onSelectionChanged: (v) => setState(() => _round = v.first),
          ),
        ]),
        const SizedBox(height: 24),
        const Text('Payment methods', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        _chips(_methods, _newMethod, 'Add method', locked: cashMethod),
        const SizedBox(height: 24),
        const Text('Quick notes', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        _chips(_notes, _newNote, 'Add note'),
        const SizedBox(height: 24),
        Align(
          alignment: Alignment.centerLeft,
          child: PBtn('Save', kind: BtnKind.accent, onTap: () => _save(context, {
                'servicePct': asNum(_service.text),
                'taxPct': asNum(_tax.text),
                'serviceOnTakeaway': _svcTake,
                'roundTo': _round,
                'methods': _methods,
                'quickNotes': _notes,
              })),
        ),
      ]);
}

// ---------------- Printers ----------------
class _PrinterSection extends StatefulWidget {
  const _PrinterSection();
  @override
  State<_PrinterSection> createState() => _PrinterSectionState();
}

class _PrinterSectionState extends State<_PrinterSection> {
  late final Map<String, dynamic> _s = StoreScope.read(context).settings;
  late final _receipt = TextEditingController(text: asStr(_s['receiptPrinter']));
  late final _kitchen = TextEditingController(text: asStr(_s['kitchenPrinter']));
  late int _paper = asInt(_s['paperWidth'], 80);
  late bool _autoK = _s['autoPrintKitchen'] == true;
  late bool _autoR = _s['autoPrintReceipt'] == true;
  late bool _drawer = _s['openDrawer'] == true;

  @override
  void dispose() {
    _receipt.dispose();
    _kitchen.dispose();
    super.dispose();
  }

  Map<String, dynamic> get _patch => {
        'receiptPrinter': _receipt.text,
        'kitchenPrinter': _kitchen.text,
        'paperWidth': _paper,
        'autoPrintKitchen': _autoK,
        'autoPrintReceipt': _autoR,
        'openDrawer': _drawer,
      };

  Future<void> _test(String target) async {
    await _save(context, _patch);
    if (!mounted) return;
    final r = await guard(context, () => StoreScope.read(context).run('printTest', {'target': target}));
    if (r != null && mounted) toast(context, 'Test page sent');
  }

  @override
  Widget build(BuildContext context) => _scroll([
        sectionTitle('Printers'),
        const Text('Network (LAN / Wi-Fi) ESC/POS printers · port 9100', style: TextStyle(color: C.muted)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _field(_receipt, 'Receipt printer IP', hint: '192.168.1.50')),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: PBtn('Test', kind: BtnKind.outline, height: 50, onTap: () => _test('receipt')),
          ),
        ]),
        Row(children: [
          Expanded(child: _field(_kitchen, 'Kitchen printer IP', hint: '192.168.1.51')),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: PBtn('Test', kind: BtnKind.outline, height: 50, onTap: () => _test('kitchen')),
          ),
        ]),
        Row(children: [
          const Expanded(child: Text('Paper width')),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 58, label: Text('58 mm')),
              ButtonSegment(value: 80, label: Text('80 mm')),
            ],
            selected: {_paper},
            onSelectionChanged: (v) => setState(() => _paper = v.first),
          ),
        ]),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _autoK,
          onChanged: (v) => setState(() => _autoK = v),
          title: const Text('Print kitchen ticket on send'),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _autoR,
          onChanged: (v) => setState(() => _autoR = v),
          title: const Text('Print receipt after payment'),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _drawer,
          onChanged: (v) => setState(() => _drawer = v),
          title: const Text('Open cash drawer on cash payment'),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: PBtn('Save', kind: BtnKind.accent, onTap: () => _save(context, _patch)),
        ),
      ]);
}

// ---------------- Devices ----------------
class _DevicesSection extends StatefulWidget {
  const _DevicesSection();
  @override
  State<_DevicesSection> createState() => _DevicesSectionState();
}

class _DevicesSectionState extends State<_DevicesSection> {
  Map<String, dynamic>? _info;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    final r = await guard(context, () => StoreScope.read(context).run('pairInfo'));
    if (r is Map && mounted) setState(() => _info = r.cast<String, dynamic>());
  }

  Future<void> _regen() async {
    if (!await confirmDialog(context, 'New pairing code?',
        message: 'All tablets must be paired again.', ok: 'Change', danger: true)) {
      return;
    }
    if (!mounted) return;
    final s = StoreScope.read(context);
    await guard(context, () => s.run('regenPair'));
    // This device's own key changes too when it is a tablet.
    if (!s.isMain) {
      await s.unpair();
      return;
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final ips = ((_info?['ips'] as List?) ?? const []).map((e) => e.toString()).toList();
    return _scroll([
      sectionTitle('Devices'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.isMain ? 'This device: Main' : 'This device: Tablet',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          if (!s.isMain) Text('Main device: ${s.cfg.host}:${s.cfg.port}', style: const TextStyle(color: C.muted)),
          if (s.isMain && s.serverError != null) Text(s.serverError!, style: const TextStyle(color: C.red)),
        ]),
      ),
      const SizedBox(height: 16),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Pair a tablet', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          const Text('Main device address', style: TextStyle(color: C.muted)),
          if (s.isMain)
            Text(ips.isEmpty ? '—' : ips.join('   ·   '), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700))
          else
            Text(s.cfg.host, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          const Text('Pairing code', style: TextStyle(color: C.muted)),
          Text(asStr(_info?['code']).isEmpty ? '······' : asStr(_info?['code']),
              style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 6)),
          const SizedBox(height: 12),
          Row(children: [
            PBtn('New code', kind: BtnKind.outline, height: 48, onTap: _regen),
            if (!s.isMain) ...[
              const SizedBox(width: 12),
              PBtn('Change main device', kind: BtnKind.outline, height: 48, onTap: () async {
                if (await confirmDialog(context, 'Unpair this tablet?')) await s.unpair();
              }),
            ],
          ]),
        ]),
      ),
    ]);
  }
}

// ---------------- Backup ----------------
class _BackupSection extends StatefulWidget {
  const _BackupSection();
  @override
  State<_BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends State<_BackupSection> {
  Map<String, dynamic>? _info;
  bool _busy = false;
  late final Map<String, dynamic> _s = StoreScope.read(context).settings;
  late final _dir2 = TextEditingController(text: asStr(_s['backupDir2']));
  late final _keep = TextEditingController(text: '${asInt(_s['keepBackups'], 30)}');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _dir2.dispose();
    _keep.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final r = await guard(context, () => StoreScope.read(context).run('backupInfo'));
    if (r is Map && mounted) setState(() => _info = r.cast<String, dynamic>());
  }

  Future<void> _backup() async {
    setState(() => _busy = true);
    final r = await guard(context, () => StoreScope.read(context).run('backupNow'));
    if (!mounted) return;
    setState(() => _busy = false);
    if (r is Map) {
      toast(context, r['copyError'] != null ? r['copyError'].toString() : 'Backup saved', error: r['copyError'] != null);
    }
    await _load();
  }

  Future<void> _restore(String name) async {
    if (!await confirmDialog(context, 'Restore $name?',
        message: 'Current data is backed up first, then replaced by this backup. Everyone is logged out.',
        ok: 'Restore',
        danger: true)) {
      return;
    }
    if (!mounted) return;
    final s = StoreScope.read(context);
    setState(() => _busy = true);
    await guard(context, () => s.restore(name));
    if (mounted) setState(() => _busy = false);
  }

  String _size(int b) => b > 1024 * 1024 ? '${(b / 1024 / 1024).toStringAsFixed(1)} MB' : '${(b / 1024).round()} KB';

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final files = ((_info?['files'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final ok = _info?['integrity'] == 'ok';
    final last = _info?['last'];
    return _scroll([
      sectionTitle('Backup'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(ok ? Icons.verified_outlined : Icons.error_outline, color: ok ? C.green : C.red),
            const SizedBox(width: 8),
            Text(_info == null ? 'Checking…' : (ok ? 'Database OK' : 'Database problem: ${_info!['integrity']}'),
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 8),
          Text('Last backup: ${last == null ? 'never' : dateTime(asInt(last))}', style: const TextStyle(color: C.muted)),
          Text('Auto backup every 12 hours', style: const TextStyle(color: C.muted)),
          if (_info != null) SelectableText('${_info!['backupDir']}', style: const TextStyle(color: C.muted, fontSize: 12)),
          const SizedBox(height: 12),
          PBtn('Backup now', icon: Icons.backup_outlined, kind: BtnKind.accent, onTap: _busy ? null : _backup),
        ]),
      ),
      const SizedBox(height: 16),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Second copy', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('USB drive or a Google Drive / OneDrive folder on the main PC', style: TextStyle(color: C.muted)),
          const SizedBox(height: 12),
          _field(_dir2, 'Folder', hint: r'E:\POS-Backup'),
          _field(_keep, 'Keep last (backups)', number: true),
          Align(
            alignment: Alignment.centerLeft,
            child: PBtn('Save', kind: BtnKind.outline, height: 48, onTap: () => _save(context, {
                  'backupDir2': _dir2.text,
                  'keepBackups': asInt(_keep.text, 30),
                })),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      Panel(
        padding: const EdgeInsets.all(8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Backups', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          if (files.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('—')),
          for (final f in files)
            ListTile(
              dense: true,
              title: Text(asStr(f['name'])),
              subtitle: Text('${dateTime(asInt(f['at']))} · ${_size(asInt(f['size']))}'),
              trailing: s.isMain
                  ? TextButton(onPressed: _busy ? null : () => _restore(asStr(f['name'])), child: const Text('Restore'))
                  : null,
            ),
        ]),
      ),
    ]);
  }
}
