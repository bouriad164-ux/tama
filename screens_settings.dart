import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app.dart';
import 'sha.dart';
import 'printer.dart';
import 'store.dart';
import 'theme.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('الإعدادات'),
            bottom: const TabBar(
              isScrollable: true,
              indicatorColor: C.accent,
              labelColor: C.accent,
              unselectedLabelColor: C.sub,
              tabs: [
                Tab(text: 'المستخدمون'),
                Tab(text: 'المنتجات'),
                Tab(text: 'المحل'),
                Tab(text: 'نسخ احتياطي'),
              ],
            ),
          ),
          body: const TabBarView(children: [_UsersTab(), _ProductsTab(), _ShopTab(), _BackupTab()]),
        ),
      );
}

// ───────────────────────── المستخدمون (النُّدل) ─────────────────────────
class _UsersTab extends StatelessWidget {
  const _UsersTab();

  Future<void> edit(BuildContext c, [Map? u]) async {
    final name = TextEditingController(text: u == null ? '' : '${u['name']}');
    final pin = TextEditingController();
    var role = u == null ? 'waiter' : '${u['role']}';
    await showDialog(
      context: c,
      builder: (dc) => StatefulBuilder(
        builder: (dc, ss) => AlertDialog(
          backgroundColor: C.card,
          title: Text(u == null ? 'مستخدم جديد' : 'تعديل المستخدم'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: deco('الاسم')),
              const SizedBox(height: 12),
              Wrap(spacing: 8, children: [
                for (final r in roles.entries)
                  ChoiceChip(label: Text(r.value), selected: role == r.key, onSelected: (_) => ss(() => role = r.key)),
              ]),
              const SizedBox(height: 12),
              TextField(
                controller: pin,
                keyboardType: TextInputType.number,
                maxLength: 4,
                decoration: deco(u == null ? 'الرقم السري (4 أرقام)' : 'رقم سري جديد (اتركه فارغًا لإبقاء القديم)'),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dc), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () async {
                final ok = await act('userSave', {
                  'old': u == null ? null : u['name'],
                  'name': name.text,
                  'role': role,
                  'pin': pin.text,
                });
                if (ok) {
                  if (u != null && u['name'] == app.user) app.renamedSelf(name.text.trim());
                  if (dc.mounted) Navigator.pop(dc);
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: app,
        builder: (_, __) {
          final us = app.store.users;
          return ListView(padding: const EdgeInsets.all(12), children: [
            ElevatedButton.icon(
              onPressed: () => edit(context),
              icon: const Icon(Icons.person_add),
              label: const Text('إضافة مستخدم / نادل'),
            ),
            const SizedBox(height: 10),
            for (final u in us)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  onTap: () => edit(context, u as Map),
                  leading: const Icon(Icons.person, color: C.accent),
                  title: Text('${u['name']}'),
                  subtitle: Text(roles['${u['role']}'] ?? ''),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: C.bill),
                    onPressed: () async {
                      if (await confirmDlg(context, 'حذف المستخدم "${u['name']}"؟')) {
                        act('userDel', {'name': u['name']});
                      }
                    },
                  ),
                ),
              ),
          ]);
        },
      );
}

// ───────────────────────── المنتجات والفئات ─────────────────────────
class _ProductsTab extends StatefulWidget {
  const _ProductsTab();
  @override
  State<_ProductsTab> createState() => _ProductsTabState();
}

class _ProductsTabState extends State<_ProductsTab> {
  String? cat;
  final search = TextEditingController();

  Future<void> editProd([Map? p]) async {
    final cats = app.store.cats.map((e) => '$e').toList();
    final name = TextEditingController(text: p == null ? '' : '${p['name']}');
    final price = TextEditingController(text: p == null ? '' : '${p['price']}');
    final cost = TextEditingController(text: p == null || (p['cost'] ?? 0) == 0 ? '' : fmt(p['cost'] as num));
    var c = p == null ? (cat ?? (cats.isEmpty ? '' : cats.first)) : '${p['cat']}';
    var on = p == null ? true : p['on'] == true;
    await showDialog(
      context: context,
      builder: (dc) => StatefulBuilder(
        builder: (dc, ss) => AlertDialog(
          backgroundColor: C.card,
          title: Text(p == null ? 'منتج جديد' : 'تعديل المنتج'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: deco('اسم المنتج')),
              const SizedBox(height: 10),
              TextField(controller: price, keyboardType: TextInputType.number, decoration: deco('سعر البيع (درهم)')),
              const SizedBox(height: 10),
              TextField(
                controller: cost,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: deco('سعر التكلفة (لحساب الربح)'),
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 6, runSpacing: 4, children: [
                for (final x in cats) ChoiceChip(label: Text(x), selected: c == x, onSelected: (_) => ss(() => c = x)),
              ]),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('متوفر للبيع'),
                value: on,
                activeColor: C.accent,
                onChanged: (v) => ss(() => on = v),
              ),
            ]),
          ),
          actions: [
            if (p != null)
              TextButton(
                onPressed: () async {
                  if (await confirmDlg(context, 'حذف المنتج "${p['name']}"؟')) {
                    final ok = await act('prodDel', {'id': p['id']});
                    if (ok && dc.mounted) Navigator.pop(dc);
                  }
                },
                child: const Text('حذف', style: TextStyle(color: C.bill)),
              ),
            TextButton(onPressed: () => Navigator.pop(dc), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () async {
                final ok = await act('prodSave', {
                  'id': p == null ? null : p['id'],
                  'name': name.text,
                  'price': int.tryParse(price.text.trim()) ?? 0,
                  'cost': double.tryParse(cost.text.trim().replaceAll(',', '.')) ?? 0,
                  'cat': c,
                  'on': on,
                });
                if (ok && dc.mounted) Navigator.pop(dc);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> catMenu(String v, String cur) async {
    if (v == 'add') {
      final n = await askText(context, 'فئة جديدة');
      if (n != null && await act('catAdd', {'name': n})) setState(() => cat = n);
    } else if (v == 'rename') {
      final n = await askText(context, 'تعديل اسم الفئة', initial: cur);
      if (n != null && await act('catRename', {'old': cur, 'name': n})) setState(() => cat = n);
    } else if (v == 'del') {
      if (await confirmDlg(context, 'حذف الفئة "$cur"؟')) {
        if (await act('catDel', {'name': cur})) setState(() => cat = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: app,
        builder: (_, __) {
          final cats = app.store.cats.map((e) => '$e').toList();
          final sel = (cat != null && cats.contains(cat)) ? cat : (cats.isEmpty ? null : cats.first);
          final q = search.text.trim().toLowerCase();
          final ps = app.store.items
              .where((e) => q.isEmpty ? e['cat'] == sel : '${e['name']}'.toLowerCase().contains(q))
              .toList();
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: TextField(
                controller: search,
                onChanged: (_) => setState(() {}),
                decoration: deco('بحث عن منتج').copyWith(prefixIcon: const Icon(Icons.search)),
              ),
            ),
            SizedBox(
              height: 56,
              child: Row(children: [
                Expanded(
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.all(8),
                    children: [
                      for (final c in cats)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ChoiceChip(
                            label: Text(c, style: TextStyle(color: sel == c ? C.onAccent : C.text)),
                            selected: sel == c,
                            selectedColor: C.accent,
                            backgroundColor: C.card2,
                            onSelected: (_) => setState(() {
                              cat = c;
                              search.clear();
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert),
                  color: C.card2,
                  onSelected: (v) => catMenu(v, sel ?? ''),
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'add', child: Text('فئة جديدة')),
                    if (sel != null) const PopupMenuItem(value: 'rename', child: Text('تعديل اسم الفئة الحالية')),
                    if (sel != null) const PopupMenuItem(value: 'del', child: Text('حذف الفئة الحالية')),
                  ],
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: cats.isEmpty ? null : () => editProd(),
                  icon: const Icon(Icons.add),
                  label: const Text('إضافة منتج'),
                ),
              ),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.all(12), children: [
                for (final p in ps)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(12)),
                    child: ListTile(
                      onTap: () => editProd(p as Map),
                      title: Text('${p['name']}', style: TextStyle(color: p['on'] == true ? C.text : C.sub)),
                      subtitle: Text(
                        'البيع: ${p['price']}   •   التكلفة: ${fmt((p['cost'] ?? 0) as num)}'
                        '${q.isNotEmpty ? '   •   ${p['cat']}' : ''}',
                        style: const TextStyle(color: C.sub, fontSize: 12),
                      ),
                      trailing: p['on'] == true
                          ? const Icon(Icons.check_circle, color: C.free)
                          : const Icon(Icons.visibility_off, color: C.sub),
                    ),
                  ),
              ]),
            ),
          ]);
        },
      );
}

// ───────────────────────── بيانات المحل ─────────────────────────
class _ShopTab extends StatefulWidget {
  const _ShopTab();
  @override
  State<_ShopTab> createState() => _ShopTabState();
}

class _ShopTabState extends State<_ShopTab> {
  final name = TextEditingController(text: '${app.store.shop['name']}');
  final addr = TextEditingController(text: '${app.store.shop['addr']}');
  final tel = TextEditingController(text: '${app.store.shop['tel']}');
  final printerIp = TextEditingController(text: '${app.store.shop['printerIp'] ?? ''}');
  final tables = TextEditingController(text: '${app.store.shop['tables'] ?? 10}');
  final tablesOut = TextEditingController(text: '${app.store.shop['tablesOut'] ?? 0}');
  final dayStart = TextEditingController(text: '${app.store.shop['dayStart'] ?? 5}');
  final notes = TextEditingController(text: app.store.notes.join('، '));

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: name, decoration: deco('اسم المحل (يظهر في الفاتورة)')),
        const SizedBox(height: 12),
        TextField(controller: addr, decoration: deco('العنوان')),
        const SizedBox(height: 12),
        TextField(controller: tel, decoration: deco('الهاتف')),
        const SizedBox(height: 12),
        TextField(
          controller: printerIp,
          keyboardType: TextInputType.number,
          decoration: deco('عنوان الطابعة IP (اتركه فارغًا لإيقاف الطباعة)', hint: '192.168.0.93'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.print),
          label: const Text('تجربة الطباعة'),
          onPressed: () async {
            final ip = printerIp.text.trim();
            if (ip.isEmpty) {
              toast('اكتب عنوان الطابعة أولًا', err: true);
              return;
            }
            final err = await Printer.printText(ip, 'TEST IMPRIMANTE\nTama\nEpson TM-T88V\nMerci pour votre visite');
            if (err == null) {
              toast('تم إرسال ورقة التجربة');
            } else {
              toast(err, err: true);
            }
          },
        ),
        const SizedBox(height: 12),
        TextField(controller: tables, keyboardType: TextInputType.number, decoration: deco('عدد طاولات الداخل')),
        const SizedBox(height: 12),
        TextField(controller: tablesOut, keyboardType: TextInputType.number, decoration: deco('عدد طاولات الخارج')),
        const SizedBox(height: 12),
        TextField(
          controller: dayStart,
          keyboardType: TextInputType.number,
          decoration: deco('ساعة بداية يوم العمل (0-12)', hint: 'مثلًا 5: ما قبل الخامسة صباحًا يُحسب من اليوم السابق'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: notes,
          maxLines: 2,
          decoration: deco('ملاحظات سريعة للمطبخ (افصل بينها بفاصلة)'),
        ),
        const SizedBox(height: 18),
        ElevatedButton(
          onPressed: () async {
            final ok = await act('shopSave', {
              'name': name.text,
              'addr': addr.text,
              'tel': tel.text,
              'printerIp': printerIp.text.trim(),
              'tables': int.tryParse(tables.text.trim()) ?? 10,
              'tablesOut': int.tryParse(tablesOut.text.trim()) ?? 0,
              'dayStart': int.tryParse(dayStart.text.trim()) ?? 5,
              'notes': notes.text.split(RegExp(r'[,،]')),
            });
            if (ok) toast('تم حفظ بيانات المحل');
          },
          child: const Text('حفظ'),
        ),
      ]);
}

// ───────────────────────── نسخ احتياطي ─────────────────────────
class _BackupTab extends StatelessWidget {
  const _BackupTab();

  Future<void> restore(BuildContext c) async {
    final t = TextEditingController();
    await showDialog(
      context: c,
      builder: (dc) => AlertDialog(
        backgroundColor: C.card,
        title: const Text('استرجاع نسخة احتياطية'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('⚠ سيتم استبدال كل البيانات الحالية (المنتجات، المستخدمون، المبيعات).',
                style: TextStyle(color: C.busy)),
            const SizedBox(height: 10),
            TextField(controller: t, maxLines: 5, decoration: deco('الصق نص النسخة الاحتياطية هنا')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              final err = app.store.restore(t.text.trim());
              if (err != null) {
                toast(err, err: true);
              } else {
                Navigator.pop(dc);
                toast('تم الاسترجاع بنجاح');
              }
            },
            child: const Text('استرجاع'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        const Text(
          'البيانات محفوظة داخل جهاز الكاشير فقط. انسخ نسخة احتياطية بانتظام والصقها '
          'في واتساب (رسائل لنفسك) أو في ملاحظات حتى لا تضيع المبيعات إذا تعطل الهاتف.',
          style: TextStyle(color: C.sub, height: 1.5),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: () {
            final t = app.store.backupText();
            Clipboard.setData(ClipboardData(text: t));
            toast('تم نسخ النسخة الاحتياطية (${(t.length / 1024).round()} ك.ب) — الصقها في مكان آمن');
          },
          icon: const Icon(Icons.copy),
          label: const Text('نسخ نسخة احتياطية إلى الحافظة'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => restore(context),
          icon: const Icon(Icons.restore),
          label: const Text('استرجاع من نسخة احتياطية'),
        ),
        const SizedBox(height: 24),
        const Text('عنوان هذا الجهاز لاتصال هواتف النُّدل:', style: TextStyle(color: C.sub)),
        const SizedBox(height: 6),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(app.myIps.isEmpty ? '—' : '${app.myIps.join(' / ')}  :$kPort',
              style: const TextStyle(fontSize: 16)),
        ),
      ]);
}
