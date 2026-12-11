import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app.dart';
import 'sha.dart';
import 'store.dart';
import 'theme.dart';

class OrderPage extends StatefulWidget {
  final String k;
  const OrderPage(this.k, {Key? key}) : super(key: key);
  @override
  State<OrderPage> createState() => _OrderPageState();
}

class _OrderPageState extends State<OrderPage> {
  String? cat;

  Map? get o => app.store.orders[widget.k] as Map?;
  List get its => o == null ? const [] : o!['items'] as List;
  int qtyOf(dynamic id) => its.where((e) => e['id'] == id).fold<int>(0, (s, e) => s + (e['q'] as int));

  // ───────── إجراءات ─────────
  Future<void> noteDlg(Map e) async {
    final t = TextEditingController(text: '${e['note']}');
    await showDialog(
      context: context,
      builder: (dc) => AlertDialog(
        backgroundColor: C.card,
        title: Text('${e['n']}'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: 6, runSpacing: 4, children: [
              for (final q in app.store.notes)
                ActionChip(
                  label: Text('$q'),
                  onPressed: () => t.text = t.text.isEmpty ? '$q' : '${t.text}, $q',
                ),
            ]),
            const SizedBox(height: 10),
            TextField(controller: t, decoration: deco('ملاحظة')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dc);
              act('note', {'k': widget.k, 'u': e['u'], 'note': t.text});
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  Future<void> send() async {
    await act('send', {'k': widget.k}, (r) {
      if (mounted) showText(context, 'تذكرة المطبخ', '${(r as Map)['ticket']}');
    });
  }

  Future<void> askBill() async {
    await act('askbill', {'k': widget.k}, (_) {
      if (!mounted || o == null) return;
      final tot = orderTotal(o!);
      toast('تم إبلاغ الكاشير بطلب الحساب');
      showText(context, 'الفاتورة', billText(app.store.shop, whereOf(widget.k), its, tot, 0, tot));
    });
  }

  Future<void> delOrder() async {
    if (!await confirmDlg(context, 'حذف هذا الطلب نهائيًا؟')) return;
    final ok = await act('delOrder', {'k': widget.k});
    if (ok && mounted) Navigator.pop(context);
  }

  Future<void> pay() async {
    if (o == null) return;
    final sub = orderTotal(o!);
    final unsent = its.any((e) => e['s'] != true);
    var d = 0;
    var m = 'cash';
    final dc = TextEditingController();
    await showDialog(
      context: context,
      builder: (dlg) => StatefulBuilder(builder: (dlg, ss) {
        final f = d > 0 ? (sub * (100 - d) / 100).round() : sub;
        return AlertDialog(
          backgroundColor: C.card,
          title: const Text('الدفع'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (unsent)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('⚠ يوجد أصناف لم تُرسل للمطبخ', style: TextStyle(color: C.busy)),
                ),
              Text('${fmt(f)} درهم', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: C.accent)),
              if (d > 0) Text('بعد خصم $d% من ${fmt(sub)}', style: const TextStyle(color: C.sub)),
              const SizedBox(height: 12),
              if (app.role == 'admin') ...[
                Wrap(spacing: 6, children: [
                  for (final p in const [0, 5, 10, 15, 20])
                    ChoiceChip(
                      label: Text(p == 0 ? 'بدون خصم' : '$p%'),
                      selected: d == p,
                      onSelected: (_) => ss(() {
                        d = p;
                        dc.clear();
                      }),
                    ),
                ]),
                const SizedBox(height: 8),
                TextField(
                  controller: dc,
                  keyboardType: TextInputType.number,
                  decoration: deco('خصم % مخصص'),
                  onChanged: (v) => ss(() => d = (int.tryParse(v) ?? 0).clamp(0, 100).toInt()),
                ),
                const SizedBox(height: 12),
              ],
              Wrap(spacing: 8, children: [
                ChoiceChip(label: const Text('نقدًا'), selected: m == 'cash', onSelected: (_) => ss(() => m = 'cash')),
                ChoiceChip(label: const Text('بطاقة'), selected: m == 'card', onSelected: (_) => ss(() => m = 'card')),
              ]),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dlg), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(dlg);
                await act('pay', {'k': widget.k, 'disc': d, 'm': m}, (r) async {
                  if (!mounted) return;
                  await showText(context, 'الفاتورة', '${(r as Map)['bill']}');
                  if (mounted) Navigator.pop(context);
                });
              },
              child: const Text('تأكيد الدفع'),
            ),
          ],
        );
      }),
    );
  }

  // ───────── عناصر الواجهة ─────────
  Widget line(Map e) {
    final sent = e['s'] == true;
    final note = '${e['note']}';
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: sent ? C.card.withOpacity(0.55) : C.card,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        if (sent)
          const Padding(padding: EdgeInsets.all(10), child: Icon(Icons.check_circle, color: C.free, size: 22))
        else
          Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: () => act('chg', {'k': widget.k, 'u': e['u'], 'd': -1}),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.add_circle, color: C.accent),
              onPressed: () => act('chg', {'k': widget.k, 'u': e['u'], 'd': 1}),
            ),
          ]),
        Expanded(
          child: InkWell(
            onTap: sent ? null : () => noteDlg(e),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${e['q']} × ${e['n']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                if (note.isNotEmpty) Text('📝 $note', style: const TextStyle(color: C.busy, fontSize: 12)),
              ]),
            ),
          ),
        ),
        Text(fmt((e['q'] as num) * (e['p'] as num)), style: const TextStyle(fontSize: 15)),
        const SizedBox(width: 8),
      ]),
    );
  }

  Widget actionBar() {
    final total = o == null ? 0 : orderTotal(o!);
    final unsent = its.any((e) => e['s'] != true);
    return Container(
      color: C.card,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const Text('المجموع', style: TextStyle(color: C.sub, fontSize: 15)),
          const Spacer(),
          Text('${fmt(total)} درهم', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: C.accent)),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
            child: ElevatedButton.icon(
              onPressed: unsent ? send : null,
              icon: const Icon(Icons.send, size: 18),
              label: const Text('للمطبخ'),
            ),
          ),
          if (app.role == 'waiter') ...[
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: its.isEmpty ? null : askBill,
                icon: const Icon(Icons.receipt_long, size: 18),
                label: const Text('طلب الحساب'),
              ),
            ),
          ] else ...[
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: its.isEmpty ? null : pay,
                icon: const Icon(Icons.payments, size: 18),
                label: const Text('الدفع'),
              ),
            ),
          ],
        ]),
      ]),
    );
  }

  Widget tiles(String? sel) {
    final ps = app.store.items.where((e) => e['cat'] == sel && e['on'] == true).toList();
    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 128,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.15,
      ),
      itemCount: ps.length,
      itemBuilder: (_, i) {
        final p = ps[i];
        final q = qtyOf(p['id']);
        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            HapticFeedback.selectionClick();
            act('add', {'k': widget.k, 'pid': p['id']});
          },
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: C.card2,
              borderRadius: BorderRadius.circular(14),
              border: q > 0 ? Border.all(color: C.accent, width: 1.5) : null,
            ),
            child: Stack(children: [
              Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${p['name']}',
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text('${p['price']} د', style: const TextStyle(color: C.accent, fontWeight: FontWeight.bold)),
                ]),
              ),
              if (q > 0)
                Positioned(
                  top: 0,
                  left: 0,
                  child: CircleAvatar(
                    radius: 11,
                    backgroundColor: C.accent,
                    child: Text('$q', style: const TextStyle(color: C.onAccent, fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                ),
            ]),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: app,
        builder: (_, __) {
          final cats = app.store.cats.map((e) => '$e').toList();
          final sel = (cat != null && cats.contains(cat)) ? cat : (cats.isEmpty ? null : cats.first);
          return Scaffold(
            appBar: AppBar(
              title: Text(whereAr(widget.k)),
              actions: [
                if (app.role == 'admin' && o != null && its.isNotEmpty)
                  IconButton(tooltip: 'حذف الطلب', icon: const Icon(Icons.delete_outline), onPressed: delOrder),
              ],
            ),
            body: Column(children: [
              if (app.mode == 'client' && !app.connected) banner('غير متصل بالكاشير... جارٍ إعادة الاتصال', C.bill),
              // الأصناف (الفئات)
              SizedBox(
                height: 54,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  children: [
                    for (final c in cats)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ChoiceChip(
                          label: Text(c, style: TextStyle(color: sel == c ? C.onAccent : C.text, fontWeight: FontWeight.w600)),
                          selected: sel == c,
                          selectedColor: C.accent,
                          backgroundColor: C.card2,
                          onSelected: (_) => setState(() => cat = c),
                        ),
                      ),
                  ],
                ),
              ),
              // الطلبات
              Expanded(
                child: its.isEmpty
                    ? const Center(child: Text('اضغط على منتج في الأسفل لإضافته', style: TextStyle(color: C.sub)))
                    : ListView(padding: const EdgeInsets.only(top: 4, bottom: 6), children: [for (final e in its) line(e)]),
              ),
              actionBar(),
              // المنتجات
              SizedBox(height: MediaQuery.of(context).size.height * 0.36, child: tiles(sel)),
            ]),
          );
        },
      );
}
