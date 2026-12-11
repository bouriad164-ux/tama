import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app.dart';
import 'sha.dart';
import 'store.dart';
import 'theme.dart';

class ReportScreen extends StatefulWidget {
  const ReportScreen({Key? key}) : super(key: key);
  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  late String from;
  late String to;
  late String today;

  bool get profit => app.role == 'admin'; // الكاشير لا يرى التكلفة والربح

  @override
  void initState() {
    super.initState();
    today = app.store.dayKey(DateTime.now());
    from = today;
    to = today;
  }

  void preset(String f, String t) => setState(() {
        from = f;
        to = t;
      });

  Future<void> pick(bool isFrom) async {
    final r = await showDatePicker(
      context: context,
      initialDate: DateTime.parse(isFrom ? from : to),
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
    );
    if (r == null) return;
    setState(() {
      if (isFrom) {
        from = ymd(r);
        if (to.compareTo(from) < 0) to = from;
      } else {
        to = ymd(r);
        if (from.compareTo(to) > 0) from = to;
      }
    });
  }

  /// نص الورقة (للعرض والنسخ إلى واتساب)
  String sheet(Map r) {
    final b = StringBuffer();
    b.writeln('${app.store.shop['name']}');
    b.writeln(from == to ? 'ورقة نهاية اليوم: $from' : 'تقرير من $from إلى $to');
    b.writeln('━━━━━━━━━━━━━━━━━━');
    b.writeln('عدد الطلبات: ${r['n']}');
    b.writeln('المبيعات: ${fmt(r['net'] as num)} درهم');
    b.writeln('   نقدًا: ${fmt(r['cash'] as num)}   |   بطاقة: ${fmt(r['card'] as num)}');
    if ((r['disc'] as num) > 0) b.writeln('الخصومات: ${fmt(r['disc'] as num)}');
    if (profit) {
      b.writeln('التكلفة: ${fmt(r['cost'] as num)}');
      b.writeln('الربح: ${fmt(r['profit'] as num)} درهم');
    }
    b.writeln('━━━━━━━━━━━━━━━━━━');
    b.writeln('المنتجات المباعة:');
    for (final p in r['prods'] as List) {
      final rev = p['rev'] as num;
      final line = StringBuffer('• ${p['n']}: ${p['q']} ← ${fmt(rev)}');
      if (profit) line.write('  (ربح ${fmt(rev - (p['cost'] as num))})');
      b.writeln(line);
    }
    b.writeln('━━━━━━━━━━━━━━━━━━');
    b.writeln('حسب النادل:');
    for (final w in r['ws'] as List) {
      b.writeln('• ${w['n']}: ${w['c']} طلب ← ${fmt(w['v'] as num)}');
    }
    if (profit && (r['noCost'] as int) > 0) {
      b.writeln('━━━━━━━━━━━━━━━━━━');
      b.writeln('⚠ ${r['noCost']} منتج بدون سعر تكلفة، الربح غير دقيق.');
    }
    return b.toString();
  }

  Widget stat(String t, String v, {Color? c}) => Container(
        width: 150,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: const TextStyle(color: C.sub, fontSize: 12)),
          const SizedBox(height: 4),
          Text(v, style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: c ?? C.text)),
        ]),
      );

  Widget row(String a, String b, String c, String d, {bool head = false}) {
    final st = TextStyle(fontSize: head ? 12 : 14, color: head ? C.sub : C.text);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Expanded(flex: 5, child: Text(a, style: st)),
        SizedBox(width: 38, child: Text(b, style: st, textAlign: TextAlign.center)),
        SizedBox(width: 66, child: Text(c, style: st, textAlign: TextAlign.center)),
        if (profit) SizedBox(width: 66, child: Text(d, style: st, textAlign: TextAlign.center)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = app.store.report(from, to);
    final prods = r['prods'] as List;
    final ws = r['ws'] as List;
    return Scaffold(
      appBar: AppBar(title: const Text('التقرير ونهاية اليوم')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Wrap(spacing: 8, runSpacing: 4, children: [
          ChoiceChip(
              label: const Text('اليوم'),
              selected: from == today && to == today,
              onSelected: (_) => preset(today, today)),
          ChoiceChip(
              label: const Text('أمس'),
              selected: from == shiftDay(today, -1) && to == from,
              onSelected: (_) => preset(shiftDay(today, -1), shiftDay(today, -1))),
          ChoiceChip(
              label: const Text('آخر 7 أيام'),
              selected: from == shiftDay(today, -6) && to == today,
              onSelected: (_) => preset(shiftDay(today, -6), today)),
          ChoiceChip(
              label: const Text('هذا الشهر'),
              selected: from == '${today.substring(0, 8)}01' && to == today,
              onSelected: (_) => preset('${today.substring(0, 8)}01', today)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => pick(true), child: Text('من: $from'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton(onPressed: () => pick(false), child: Text('إلى: $to'))),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 10, runSpacing: 10, children: [
          stat('عدد الطلبات', '${r['n']}'),
          stat('المبيعات', '${fmt(r['net'] as num)} د', c: C.accent),
          stat('نقدًا', '${fmt(r['cash'] as num)} د'),
          stat('بطاقة', '${fmt(r['card'] as num)} د'),
          stat('الخصومات', '${fmt(r['disc'] as num)} د'),
          if (profit) stat('التكلفة', '${fmt(r['cost'] as num)} د'),
          if (profit) stat('الربح', '${fmt(r['profit'] as num)} د', c: C.free),
        ]),
        if (profit && (r['noCost'] as int) > 0)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('⚠ ${r['noCost']} منتج مباع بدون سعر تكلفة (أضفها من الإعدادات > المنتجات لتظهر الأرباح بدقة).',
                style: const TextStyle(color: C.busy, fontSize: 12)),
          ),
        const SizedBox(height: 18),
        const Text('المنتجات المباعة', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            row('المنتج', 'الكمية', 'المبيعات', 'الربح', head: true),
            const Divider(height: 1),
            if (prods.isEmpty)
              const Padding(padding: EdgeInsets.all(14), child: Text('لا توجد مبيعات في هذه الفترة', style: TextStyle(color: C.sub))),
            for (final p in prods)
              row('${p['n']}', '${p['q']}', fmt(p['rev'] as num), fmt((p['rev'] as num) - (p['cost'] as num))),
          ]),
        ),
        const SizedBox(height: 18),
        const Text('حسب النادل', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            if (ws.isEmpty) const Padding(padding: EdgeInsets.all(14), child: Text('—', style: TextStyle(color: C.sub))),
            for (final w in ws)
              ListTile(
                dense: true,
                title: Text('${w['n']}'),
                subtitle: Text('${w['c']} طلب', style: const TextStyle(color: C.sub)),
                trailing: Text('${fmt(w['v'] as num)} د', style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
          ]),
        ),
        const SizedBox(height: 22),
        ElevatedButton.icon(
          onPressed: () => showText(context, 'ورقة التقرير', sheet(r), rtl: true),
          icon: const Icon(Icons.description),
          label: const Text('عرض الورقة'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: sheet(r)));
            toast('تم نسخ التقرير — الصقه في واتساب');
          },
          icon: const Icon(Icons.copy),
          label: const Text('نسخ التقرير (واتساب)'),
        ),
        const SizedBox(height: 20),
      ]),
    );
  }
}
