import 'package:flutter/material.dart';
import 'app.dart';
import 'store.dart';
import 'theme.dart';

// ───────────────────────── اختيار نوع الجهاز ─────────────────────────
class SetupScreen extends StatelessWidget {
  const SetupScreen({Key? key}) : super(key: key);

  Widget _card(IconData ic, String t, String s, VoidCallback f) => InkWell(
        onTap: f,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(children: [
            Icon(ic, size: 42, color: C.accent),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(s, style: const TextStyle(color: C.sub)),
              ]),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.restaurant_menu, size: 64, color: C.accent),
                const SizedBox(height: 12),
                const Text('مرحبًا بك في Tama', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                const Text('ما نوع هذا الجهاز؟', style: TextStyle(color: C.sub)),
                const SizedBox(height: 28),
                _card(Icons.point_of_sale, 'جهاز الكاشير (الخادم)',
                    'تُحفظ فيه كل البيانات، ويستقبل الطلبات من هواتف النُّدل', () => app.setMode('server')),
                const SizedBox(height: 14),
                _card(Icons.phone_android, 'هاتف نادل',
                    'يتصل بجهاز الكاشير عبر الواي فاي ويرسل الطلبات', () => app.setMode('client')),
              ]),
            ),
          ),
        ),
      );
}

// ───────────────────────── اتصال النادل بالكاشير ─────────────────────────
class ConnectScreen extends StatefulWidget {
  const ConnectScreen({Key? key}) : super(key: key);
  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  final ip = TextEditingController(text: app.serverIp);
  bool busy = false;
  String msg = '';

  Future<void> find() async {
    setState(() {
      busy = true;
      msg = 'جارٍ البحث عن جهاز الكاشير...';
    });
    final r = await app.discover();
    if (!mounted) return;
    setState(() {
      busy = false;
      msg = r == null ? 'لم يتم العثور على الكاشير. أدخل العنوان يدويًا.' : 'تم العثور على الكاشير: $r';
    });
    if (r != null) {
      ip.text = r;
      app.connectTo(r);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: app,
        builder: (_, __) => Scaffold(
          appBar: AppBar(title: const Text('الاتصال بالكاشير')),
          body: ListView(padding: const EdgeInsets.all(20), children: [
            Icon(app.connected ? Icons.wifi : Icons.wifi_off, size: 64, color: app.connected ? C.free : C.busy),
            const SizedBox(height: 12),
            Text(
              app.serverIp.isEmpty
                  ? 'لم يتم تحديد جهاز الكاشير بعد'
                  : (app.connected ? 'متصل... جارٍ تحميل البيانات' : 'جارٍ الاتصال بـ ${app.serverIp} ...'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: busy ? null : find,
              icon: const Icon(Icons.search),
              label: const Text('بحث تلقائي عن الكاشير'),
            ),
            if (msg.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: C.sub)),
              ),
            const SizedBox(height: 24),
            const Text('أو أدخل عنوان الكاشير يدويًا (يظهر في شاشة الدخول على جهاز الكاشير):',
                style: TextStyle(color: C.sub)),
            const SizedBox(height: 8),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                controller: ip,
                keyboardType: TextInputType.number,
                decoration: deco('عنوان IP', hint: '192.168.1.10'),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: () => app.connectTo(ip.text), child: const Text('اتصال')),
            const SizedBox(height: 30),
            TextButton(
              onPressed: () async {
                if (await confirmDlg(context, 'تغيير نوع هذا الجهاز؟')) app.resetMode();
              },
              child: const Text('تغيير نوع الجهاز'),
            ),
          ]),
        ),
      );
}

// ───────────────────────── تسجيل الدخول ─────────────────────────
class LoginScreen extends StatelessWidget {
  const LoginScreen({Key? key}) : super(key: key);

  IconData _icon(String r) => r == 'admin'
      ? Icons.admin_panel_settings
      : r == 'cashier'
          ? Icons.payments
          : Icons.person;

  Future<void> _login(BuildContext c, String name) async {
    final pin = await showDialog<String>(context: c, builder: (_) => PinDialog(name));
    if (pin == null) return;
    try {
      final r = await app.login(name, pin);
      if (r == 0) {
        toast('الرقم السري خاطئ', err: true);
      } else if (r == 2) {
        toast('هذا هو الرقم السري الافتراضي، غيّره من الإعدادات');
      }
    } catch (e) {
      toast('$e', err: true);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: app,
        builder: (_, __) {
          final users = app.store.users;
          return Scaffold(
            appBar: AppBar(
              title: Text('${app.store.shop['name']}'),
              actions: [
                IconButton(
                  tooltip: 'تغيير نوع الجهاز',
                  icon: const Icon(Icons.settings_suggest),
                  onPressed: () async {
                    if (await confirmDlg(context, 'تغيير نوع هذا الجهاز؟')) app.resetMode();
                  },
                ),
              ],
            ),
            body: Column(children: [
              if (app.mode == 'client' && !app.connected) banner('غير متصل بالكاشير... جارٍ إعادة الاتصال', C.bill),
              if (app.serverError != null) banner(app.serverError!, C.bill),
              const Padding(
                padding: EdgeInsets.only(top: 18, bottom: 6),
                child: Text('اختر اسمك', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 170,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.1,
                  ),
                  itemCount: users.length,
                  itemBuilder: (_, i) {
                    final u = users[i];
                    return InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => _login(context, '${u['name']}'),
                      child: Container(
                        decoration: BoxDecoration(
                          color: C.card,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: C.accent.withOpacity(0.18),
                            child: Icon(_icon('${u['role']}'), color: C.accent, size: 28),
                          ),
                          const SizedBox(height: 10),
                          Text('${u['name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          Text(roles['${u['role']}'] ?? '', style: const TextStyle(color: C.sub, fontSize: 12)),
                        ]),
                      ),
                    );
                  },
                ),
              ),
              if (app.isServer && app.myIps.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      'Server: ${app.myIps.join(' / ')}  :$kPort',
                      style: const TextStyle(color: C.sub, fontSize: 12),
                    ),
                  ),
                ),
            ]),
          );
        },
      );
}

// ───────────────────────── لوحة الرقم السري ─────────────────────────
class PinDialog extends StatefulWidget {
  final String name;
  const PinDialog(this.name, {Key? key}) : super(key: key);
  @override
  State<PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<PinDialog> {
  String pin = '';

  void tap(String d) {
    if (pin.length >= 4) return;
    setState(() => pin += d);
    if (pin.length == 4) Navigator.pop(context, pin);
  }

  Widget key(String label, VoidCallback f, {IconData? icon}) => Padding(
        padding: const EdgeInsets.all(4),
        child: SizedBox(
          width: 64,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: C.card2,
              foregroundColor: C.text,
              padding: EdgeInsets.zero,
            ),
            onPressed: f,
            child: icon != null ? Icon(icon) : Text(label, style: const TextStyle(fontSize: 20)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: C.card,
        title: Text(widget.name, textAlign: TextAlign.center),
        content: Directionality(
          textDirection: TextDirection.ltr,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < 4; i++)
                Container(
                  margin: const EdgeInsets.all(6),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < pin.length ? C.accent : Colors.transparent,
                    border: Border.all(color: C.accent, width: 2),
                  ),
                ),
            ]),
            const SizedBox(height: 10),
            for (final row in const [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9']
            ])
              Row(mainAxisSize: MainAxisSize.min, children: [for (final d in row) key(d, () => tap(d))]),
            Row(mainAxisSize: MainAxisSize.min, children: [
              key('', () => Navigator.pop(context), icon: Icons.close),
              key('0', () => tap('0')),
              key('', () {
                if (pin.isNotEmpty) setState(() => pin = pin.substring(0, pin.length - 1));
              }, icon: Icons.backspace_outlined),
            ]),
          ]),
        ),
      );
}
