import 'dart:async';
import 'package:flutter/material.dart';
import 'app.dart';
import 'sha.dart';
import 'store.dart';
import 'theme.dart';
import 'screens_order.dart';
import 'screens_report.dart';
import 'screens_settings.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // لتحديث مدة فتح الطاولة كل نصف دقيقة
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void open(String k) => Navigator.push(context, MaterialPageRoute(builder: (_) => OrderPage(k)));

  String since(String? iso) {
    if (iso == null) return '';
    final m = DateTime.now().difference(DateTime.parse(iso)).inMinutes;
    return m < 60 ? '$m د' : '${m ~/ 60}س ${m % 60}د';
  }

  Widget tile(String k) {
    final o = app.store.orders[k] as Map?;
    final its = o == null ? const [] : o['items'] as List;
    final busy = its.isNotEmpty;
    // النادل لا يدخل إلا لطاولاته؛ الكاشير والمدير يدخلان لكل الطاولات
    final locked = busy && app.role == 'waiter' && o!['w'] != app.user;
    final billReq = busy && o!['st'] == 2;
    final color = locked ? C.sub : (!busy ? C.free : (billReq ? C.bill : C.busy));
    final label = locked ? 'مشغولة' : (!busy ? 'فارغة' : (billReq ? 'طلب الحساب' : 'مشغولة'));
    return InkWell(
      onTap: locked ? () => toast('هذه الطاولة تخص ${o!['w']}', err: true) : () => open(k),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.16),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color, width: 1.6),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(locked ? Icons.lock : (k.startsWith('W') ? Icons.shopping_bag : Icons.restaurant), color: color, size: 26),
          const SizedBox(height: 4),
          Text(whereAr(k), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold)),
          if (locked) ...[
            const SizedBox(height: 2),
            Text('${o!['w']}', style: const TextStyle(color: C.sub, fontSize: 12)),
          ] else if (busy) ...[
            const SizedBox(height: 2),
            Text('${fmt(orderTotal(o!))} د', style: const TextStyle(fontSize: 15)),
            Text('${o['w']} • ${since('${o['t']}')}', style: const TextStyle(color: C.sub, fontSize: 11)),
          ],
        ]),
      ),
    );
  }

  Future<void> newTake() async {
    await act('newTake', {}, (r) => open('$r'));
  }

  Widget grid(List<String> keys, String empty) {
    if (keys.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(empty, textAlign: TextAlign.center, style: const TextStyle(color: C.sub, fontSize: 15)),
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 150,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.92,
      ),
      itemCount: keys.length,
      itemBuilder: (_, i) => tile(keys[i]),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: app,
        builder: (_, __) {
          final nIn = ((app.store.shop['tables'] ?? 10) as num).toInt();
          final nOut = ((app.store.shop['tablesOut'] ?? 0) as num).toInt();
          final inKeys = <String>[for (var i = 1; i <= nIn; i++) 'T$i'];
          final outKeys = <String>[for (var i = nIn + 1; i <= nIn + nOut; i++) 'T$i'];
          final isWaiter = app.role == 'waiter';
          final takeKeys = <String>[];
          if (!isWaiter) {
            takeKeys.addAll(app.store.orders.keys
                .where((k) => '$k'.startsWith('W') && ((app.store.orders[k] as Map)['items'] as List).isNotEmpty)
                .map((k) => '$k')
                .toList()
              ..sort((a, b) => int.parse(a.substring(1)).compareTo(int.parse(b.substring(1)))));
          }
          final tabs = <Widget>[
            const Tab(text: 'الداخل'),
            const Tab(text: 'الخارج'),
            if (!isWaiter) const Tab(text: 'سفري'),
          ];
          final pages = <Widget>[
            grid(inKeys, 'لا توجد طاولات في الداخل'),
            grid(outKeys, 'لا توجد طاولات في الخارج.\nيضيفها المدير من الإعدادات (عدد طاولات الخارج).'),
            if (!isWaiter) grid(takeKeys, 'لا توجد طلبات سفرية. اضغط «سفري جديد».'),
          ];
          return DefaultTabController(
            key: ValueKey('tabs_${app.role}'),
            length: tabs.length,
            child: Scaffold(
              appBar: AppBar(
                title: Column(children: [
                  Text(app.user ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  Text(roles[app.role] ?? '', style: const TextStyle(fontSize: 12, color: C.sub)),
                ]),
                actions: [
                  if (app.canReport)
                    IconButton(
                      tooltip: 'تقرير ونهاية اليوم',
                      icon: const Icon(Icons.bar_chart),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportScreen())),
                    ),
                  if (app.canAdmin)
                    IconButton(
                      tooltip: 'الإعدادات',
                      icon: const Icon(Icons.settings),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
                    ),
                  IconButton(tooltip: 'خروج', icon: const Icon(Icons.logout), onPressed: app.logout),
                ],
                bottom: TabBar(tabs: tabs),
              ),
              floatingActionButton: !isWaiter
                  ? FloatingActionButton.extended(
                      onPressed: newTake,
                      icon: const Icon(Icons.shopping_bag),
                      label: const Text('سفري جديد'),
                    )
                  : null,
              body: Column(children: [
                if (app.mode == 'client' && !app.connected) banner('غير متصل بالكاشير... جارٍ إعادة الاتصال', C.bill),
                Expanded(child: TabBarView(children: pages)),
              ]),
            ),
          );
        },
      );
}
