import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'menu_data.dart';
import 'printer.dart';
import 'sha.dart';

class Err implements Exception {
  final String m;
  Err(this.m);
  @override
  String toString() => m;
}

const roles = <String, String>{'admin': 'مدير', 'cashier': 'كاشير', 'waiter': 'نادل'};

Future<Directory> appDir() async {
  // مجلد التطبيق الخاص (بجانب مجلد الكاش) — بدون أي حزم خارجية
  final dir = Directory('${Directory.systemTemp.parent.path}/files');
  if (!dir.existsSync()) dir.createSync(recursive: true);
  return dir;
}

String ymd(DateTime x) => '${x.year}-${two(x.month)}-${two(x.day)}';

String shiftDay(String s, int delta) {
  final p = s.split('-').map(int.parse).toList();
  return ymd(DateTime(p[0], p[1], p[2] + delta));
}

/// مفاتيح الطلبات: T1..Tn للطاولات و W1..Wn للسفري
String whereOf(String k) => k.startsWith('W') ? 'A EMPORTER ${k.substring(1)}' : 'TABLE ${k.substring(1)}';
String whereAr(String k) => k.startsWith('W') ? 'سفري ${k.substring(1)}' : 'طاولة ${k.substring(1)}';

num orderTotal(Map o) {
  num s = 0;
  for (final e in o['items'] as List) {
    s += (e['p'] as num) * (e['q'] as num);
  }
  return s;
}

String billText(Map shop, String where, List items, num sub, int disc, num tot, {int? no, DateTime? t}) {
  final dt = (t ?? DateTime.now()).toString().substring(0, 16);
  final b = StringBuffer();
  b.writeln('${shop['name']}');
  b.writeln('${shop['addr']}');
  b.writeln('${shop['tel']}');
  if (no != null) b.writeln('Ticket N° $no');
  b.writeln(dt);
  b.writeln(where);
  b.writeln('-' * 24);
  for (final e in items) {
    b.writeln('${e['q']} x ${e['n']}  ${fmt((e['q'] as num) * (e['p'] as num))}');
  }
  b.writeln('-' * 24);
  if (disc > 0) {
    b.writeln('Sous-total: ${fmt(sub)}');
    b.writeln('Remise $disc%');
  }
  b.writeln('TOTAL: ${fmt(tot)} DH');
  b.writeln();
  b.write('Merci pour votre visite');
  return b.toString();
}

Map<String, dynamic> mkUser(String name, String role, String pin) {
  final s = randomSalt();
  return <String, dynamic>{'name': name, 'role': role, 's': s, 'h': hashPin(s, pin)};
}

int _i(dynamic v) => v is num ? v.toInt() : (int.tryParse('$v') ?? 0);
num _n(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);

class Store extends ChangeNotifier {
  Map<String, dynamic> d = {};
  final List<Map<String, dynamic>> sales = [];
  bool isServer = false;
  File? _data;
  File? _salesF;
  Timer? _t;

  Map get shop => d['shop'] as Map;
  List get cats => d['cats'] as List;
  List get items => d['items'] as List;
  List get users => d['users'] as List;
  List get notes => d['notes'] as List;
  Map get orders => d['orders'] as Map;

  // ───────────── التحميل والحفظ (الخادم فقط) ─────────────
  Future<void> initServer() async {
    isServer = true;
    final dir = await appDir();
    _data = File('${dir.path}/tama_data.json');
    _salesF = File('${dir.path}/tama_sales.jsonl');
    if (_data!.existsSync()) {
      try {
        d = Map<String, dynamic>.from(jsonDecode(_data!.readAsStringSync()) as Map);
      } catch (_) {
        // ملف تالف: نحتفظ بنسخة منه ثم نبدأ بقيم افتراضية
        try {
          _data!.copySync('${_data!.path}.bad');
        } catch (_) {}
        d = _defaults();
      }
    } else {
      d = _defaults();
      _flush();
    }
    for (final e in _defaults().entries) {
      d.putIfAbsent(e.key, () => e.value);
    }
    sales.clear();
    if (_salesF!.existsSync()) {
      for (final l in _salesF!.readAsLinesSync()) {
        if (l.trim().isEmpty) continue;
        try {
          sales.add(Map<String, dynamic>.from(jsonDecode(l) as Map));
        } catch (_) {}
      }
    }
  }

  void initClient() {
    isServer = false;
    d = {};
  }

  Map<String, dynamic> _defaults() {
    final its = <Map<String, dynamic>>[];
    var n = 0;
    for (final raw in rawMenu.trim().split('\n')) {
      final l = raw.trim();
      if (l.isEmpty) continue;
      final p = l.split('|');
      its.add(<String, dynamic>{
        'id': 'p${++n}',
        'cat': p[0],
        'name': p[1],
        'price': int.parse(p[2].trim()),
        'cost': 0,
        'on': true,
      });
    }
    final cs = its.map((e) => e['cat'] as String).toSet().toList();
    return <String, dynamic>{
      'shop': <String, dynamic>{'name': 'RIAD CHICKEN', 'addr': 'Adresse ...', 'tel': 'Tel ...', 'tables': 10, 'tablesOut': 0, 'dayStart': 5},
      'cats': cs,
      'items': its,
      'users': [
        mkUser('admin', 'admin', '1234'),
        mkUser('caissier', 'cashier', '1234'),
        mkUser('serveur1', 'waiter', '1234'),
        mkUser('serveur2', 'waiter', '1234'),
      ],
      'notes': ['Sans oignon', 'Sans sauce', 'Sans fromage', 'Bien cuit', 'Epice'],
      'orders': <String, dynamic>{},
      'seq': 0,
      'uid': 0,
      'pid': n,
    };
  }

  void _flush() {
    _t?.cancel();
    final f = _data;
    if (f == null) return;
    try {
      final tmp = File('${f.path}.tmp');
      tmp.writeAsStringSync(jsonEncode(d), flush: true);
      tmp.renameSync(f.path);
    } catch (_) {}
  }

  void changed({bool now = false}) {
    if (isServer) {
      if (now) {
        _flush();
      } else {
        _t?.cancel();
        _t = Timer(const Duration(milliseconds: 400), _flush);
      }
    }
    notifyListeners();
  }

  // ───────────── مزامنة النُّدل ─────────────
  /// نسخة تُرسل للهواتف: بدون المبيعات ولا الأرقام السرية ولا أسعار التكلفة
  Map<String, dynamic> snapshot() => <String, dynamic>{
        'shop': d['shop'],
        'cats': d['cats'],
        'notes': d['notes'],
        'orders': d['orders'],
        'items': [
          for (final e in items) {for (final x in (e as Map).entries) if (x.key != 'cost') x.key: x.value}
        ],
        'users': [
          for (final u in users) {'name': u['name'], 'role': u['role']}
        ],
      };

  void applySnapshot(Map j) {
    d = Map<String, dynamic>.from(j);
    notifyListeners();
  }

  // ───────────── أدوات ─────────────
  String roleOf(String? n) {
    for (final u in users) {
      if (u['name'] == n) return '${u['role']}';
    }
    return '';
  }

  int _next(String k) {
    final v = ((d[k] ?? 0) as int) + 1;
    d[k] = v;
    return v;
  }

  Map? _prod(dynamic id) {
    for (final e in items) {
      if (e['id'] == id) return e;
    }
    return null;
  }

  Map _ord(String k) {
    final o = orders[k];
    if (o == null) throw Err('الطلب غير موجود');
    return o as Map;
  }

  /// يوم العمل: يمكن أن يمتد بعد منتصف الليل (حسب ساعة البداية في الإعدادات)
  String dayKey(DateTime t) {
    final s = ((shop['dayStart'] ?? 5) as num).toInt();
    return ymd(t.subtract(Duration(hours: s)));
  }

  // ───────────── تنفيذ الأوامر ─────────────
  dynamic handle(String a, Map<String, dynamic> g, String by) {
    final role = roleOf(by);
    bool cash() => role == 'admin' || role == 'cashier';
    void need(bool ok) {
      if (!ok) throw Err('ليست لديك صلاحية لهذا الإجراء');
    }

    void printOut(String text) {
      final ip = '${shop['printerIp'] ?? ''}'.trim();
      if (ip.isEmpty) return;
      unawaited(Printer.printText(ip, text));
    }

    // النادل لا يدخل إلا لطلباته؛ الكاشير والمدير يدخلان لكل الطلبات
    void own(String k) {
      if (role != 'waiter') return;
      if (k.startsWith('W')) throw Err('الطلبات السفرية للكاشير فقط');
      final o = orders[k];
      if (o == null) return;
      if ((o['items'] as List).isNotEmpty && o['w'] != by) {
        throw Err('هذه الطاولة تخص نادلًا آخر');
      }
    }

    switch (a) {
      case 'login':
        {
          Map? u;
          for (final e in users) {
            if (e['name'] == g['name']) u = e;
          }
          if (u == null) return {'ok': false};
          final ok = u['h'] == hashPin('${u['s']}', '${g['pin']}');
          return {'ok': ok, 'role': u['role'], 'weak': ok && '${g['pin']}' == '1234'};
        }

      case 'add':
        {
          final p = _prod(g['pid']);
          if (p == null || p['on'] != true) throw Err('المنتج غير متوفر');
          final k = '${g['k']}';
          own(k);
          final now = DateTime.now().toIso8601String();
          final o = orders.putIfAbsent(k, () => <String, dynamic>{'items': [], 'st': 1, 'w': by, 't': now}) as Map;
          final its = o['items'] as List;
          if (its.isEmpty) {
            o['w'] = by;
            o['t'] = now;
          }
          Map? f;
          for (final e in its) {
            if (e['id'] == p['id'] && e['s'] != true && e['note'] == '') {
              f = e;
              break;
            }
          }
          if (f != null) {
            f['q'] = (f['q'] as int) + 1;
          } else {
            its.add(<String, dynamic>{
              'u': _next('uid'),
              'id': p['id'],
              'n': p['name'],
              'p': p['price'],
              'q': 1,
              'note': '',
              's': false,
            });
          }
          o['st'] = 1;
          changed();
          return null;
        }

      case 'chg':
        {
          final k = '${g['k']}';
          own(k);
          final o = _ord(k);
          final its = o['items'] as List;
          final i = its.indexWhere((e) => e['u'] == g['u']);
          if (i < 0) return null;
          final e = its[i];
          if (e['s'] == true) throw Err('هذا الصنف أُرسل للمطبخ');
          e['q'] = (e['q'] as int) + _i(g['d']);
          if (e['q'] <= 0) its.removeAt(i);
          if (its.isEmpty && !k.startsWith('W')) orders.remove(k);
          changed();
          return null;
        }

      case 'note':
        {
          own('${g['k']}');
          final o = _ord('${g['k']}');
          for (final e in o['items'] as List) {
            if (e['u'] == g['u']) {
              if (e['s'] == true) throw Err('هذا الصنف أُرسل للمطبخ');
              e['note'] = '${g['note']}'.trim();
            }
          }
          changed();
          return null;
        }

      case 'send':
        {
          final k = '${g['k']}';
          own(k);
          final o = _ord(k);
          final n = (o['items'] as List).where((e) => e['s'] != true).toList();
          if (n.isEmpty) throw Err('لا توجد أصناف جديدة للإرسال');
          final now = DateTime.now();
          final lines = <String>[whereOf(k), by, '${two(now.hour)}:${two(now.minute)}', '------------'];
          for (final e in n) {
            lines.add('${e['q']} x ${e['n']}');
            if ('${e['note']}'.isNotEmpty) lines.add('   >> ${e['note']}');
            e['s'] = true;
          }
          changed();
          final ticket = lines.join('\n');
          printOut(ticket);
          return {'ticket': ticket};
        }

      case 'askbill':
        {
          own('${g['k']}');
          final o = _ord('${g['k']}');
          if ((o['items'] as List).isEmpty) throw Err('الطلب فارغ');
          o['st'] = 2;
          changed();
          return null;
        }

      case 'newTake':
        {
          var n = 1;
          while (true) {
            final o = orders['W$n'];
            if (o == null || (o['items'] as List).isEmpty) break;
            n++;
          }
          orders['W$n'] = <String, dynamic>{'items': [], 'st': 1, 'w': by, 't': DateTime.now().toIso8601String()};
          changed();
          return 'W$n';
        }

      case 'delOrder':
        {
          need(role == 'admin');
          orders.remove('${g['k']}');
          changed();
          return null;
        }

      case 'pay':
        {
          need(cash());
          final k = '${g['k']}';
          final o = _ord(k);
          final its = o['items'] as List;
          if (its.isEmpty) throw Err('الطلب فارغ');
          final sub = orderTotal(o);
          final disc = role == 'admin' ? _i(g['disc']).clamp(0, 100).toInt() : 0;
          final num tot = disc > 0 ? (sub * (100 - disc) / 100).round() : sub;
          final now = DateTime.now();
          final sale = <String, dynamic>{
            'no': _next('seq'),
            't': now.toIso8601String(),
            'day': dayKey(now),
            'k': k,
            'sub': sub,
            'disc': disc,
            'tot': tot,
            'm': g['m'] == 'card' ? 'card' : 'cash',
            'w': o['w'],
            'by': by,
            'items': [
              for (final e in its) {'n': e['n'], 'q': e['q'], 'p': e['p'], 'c': _prod(e['id'])?['cost'] ?? 0}
            ],
          };
          try {
            _salesF!.writeAsStringSync('${jsonEncode(sale)}\n', mode: FileMode.append, flush: true);
          } catch (_) {
            throw Err('تعذّر حفظ عملية البيع، حاول مرة أخرى');
          }
          sales.add(sale);
          final bill = billText(shop, whereOf(k), its, sub, disc, tot, no: sale['no'] as int, t: now);
          orders.remove(k);
          changed(now: true);
          printOut(bill);
          return {'bill': bill};
        }

      // ───── أوامر المدير ─────
      case 'userSave':
        {
          need(role == 'admin');
          final name = '${g['name']}'.trim();
          final r = '${g['role']}';
          final pin = '${g['pin'] ?? ''}'.trim();
          if (name.isEmpty) throw Err('اكتب الاسم');
          if (!roles.containsKey(r)) throw Err('الدور غير صحيح');
          if (pin.isNotEmpty && !RegExp(r'^\d{4}$').hasMatch(pin)) throw Err('الرقم السري يجب أن يكون 4 أرقام');
          Map? u;
          for (final e in users) {
            if (e['name'] == g['old']) u = e;
          }
          for (final e in users) {
            if (e['name'] == name && e != u) throw Err('هذا الاسم مستعمل');
          }
          if (u == null) {
            if (pin.isEmpty) throw Err('أدخل رقمًا سريًا من 4 أرقام');
            users.add(mkUser(name, r, pin));
          } else {
            final admins = users.where((e) => e['role'] == 'admin').length;
            if (u['role'] == 'admin' && r != 'admin' && admins < 2) throw Err('يجب أن يبقى مدير واحد على الأقل');
            u['name'] = name;
            u['role'] = r;
            if (pin.isNotEmpty) {
              final s = randomSalt();
              u['s'] = s;
              u['h'] = hashPin(s, pin);
            }
          }
          changed();
          return null;
        }

      case 'userDel':
        {
          need(role == 'admin');
          final n = g['name'];
          if (n == by) throw Err('لا يمكنك حذف حسابك الحالي');
          Map? u;
          for (final e in users) {
            if (e['name'] == n) u = e;
          }
          if (u == null) return null;
          final admins = users.where((e) => e['role'] == 'admin').length;
          if (u['role'] == 'admin' && admins < 2) throw Err('يجب أن يبقى مدير واحد على الأقل');
          users.remove(u);
          changed();
          return null;
        }

      case 'catAdd':
        {
          need(role == 'admin');
          final n = '${g['name']}'.trim();
          if (n.isEmpty || cats.contains(n)) throw Err('اسم الفئة فارغ أو مكرر');
          cats.add(n);
          changed();
          return null;
        }

      case 'catRename':
        {
          need(role == 'admin');
          final o = g['old'];
          final n = '${g['name']}'.trim();
          if (n.isEmpty || (cats.contains(n) && n != o)) throw Err('اسم الفئة فارغ أو مكرر');
          final i = cats.indexOf(o);
          if (i < 0) return null;
          cats[i] = n;
          for (final e in items) {
            if (e['cat'] == o) e['cat'] = n;
          }
          changed();
          return null;
        }

      case 'catDel':
        {
          need(role == 'admin');
          final n = g['name'];
          if (items.any((e) => e['cat'] == n)) throw Err('انقل منتجات هذه الفئة أو احذفها أولًا');
          cats.remove(n);
          changed();
          return null;
        }

      case 'prodSave':
        {
          need(role == 'admin');
          final name = '${g['name']}'.trim();
          final price = _i(g['price']);
          final cat = '${g['cat']}';
          if (name.isEmpty || price <= 0) throw Err('اكتب الاسم والسعر');
          if (!cats.contains(cat)) throw Err('اختر الفئة');
          final cost = _n(g['cost']);
          final on = g['on'] != false;
          final p = g['id'] == null ? null : _prod(g['id']);
          if (p == null) {
            items.add(<String, dynamic>{'id': 'p${_next('pid')}', 'cat': cat, 'name': name, 'price': price, 'cost': cost, 'on': on});
          } else {
            p['cat'] = cat;
            p['name'] = name;
            p['price'] = price;
            p['cost'] = cost;
            p['on'] = on;
          }
          changed();
          return null;
        }

      case 'prodDel':
        {
          need(role == 'admin');
          items.removeWhere((e) => e['id'] == g['id']);
          changed();
          return null;
        }

      case 'shopSave':
        {
          need(role == 'admin');
          shop['name'] = '${g['name']}'.trim();
          shop['addr'] = '${g['addr']}'.trim();
          shop['tel'] = '${g['tel']}'.trim();
          shop['printerIp'] = '${g['printerIp'] ?? ''}'.trim();
          shop['tables'] = _i(g['tables']).clamp(1, 60).toInt();
          shop['tablesOut'] = _i(g['tablesOut']).clamp(0, 60).toInt();
          shop['dayStart'] = _i(g['dayStart']).clamp(0, 12).toInt();
          if (g['notes'] is List) {
            d['notes'] = [
              for (final x in g['notes'] as List)
                if ('$x'.trim().isNotEmpty) '$x'.trim()
            ];
          }
          changed();
          return null;
        }
    }
    throw Err('أمر غير معروف');
  }

  // ───────────── التقارير (جهاز الكاشير) ─────────────
  Map<String, dynamic> report(String from, String to) {
    var n = 0;
    num sub = 0, net = 0, cash = 0, card = 0, cost = 0;
    final prods = <String, Map<String, dynamic>>{};
    final ws = <String, Map<String, dynamic>>{};
    for (final s in sales) {
      final day = '${s['day']}';
      if (day.compareTo(from) < 0 || day.compareTo(to) > 0) continue;
      n++;
      final tot = s['tot'] as num;
      sub += s['sub'] as num;
      net += tot;
      if (s['m'] == 'card') {
        card += tot;
      } else {
        cash += tot;
      }
      final w = ws.putIfAbsent('${s['w']}', () => <String, dynamic>{'n': '${s['w']}', 'c': 0, 'v': 0});
      w['c'] = (w['c'] as int) + 1;
      w['v'] = (w['v'] as num) + tot;
      for (final it in s['items'] as List) {
        final q = it['q'] as int;
        final p = it['p'] as num;
        final c = (it['c'] ?? 0) as num;
        final r = prods.putIfAbsent('${it['n']}', () => <String, dynamic>{'n': '${it['n']}', 'q': 0, 'rev': 0, 'cost': 0});
        r['q'] = (r['q'] as int) + q;
        r['rev'] = (r['rev'] as num) + p * q;
        r['cost'] = (r['cost'] as num) + c * q;
        cost += c * q;
      }
    }
    final pl = prods.values.toList()..sort((a, b) => (b['q'] as int).compareTo(a['q'] as int));
    final wl = ws.values.toList()..sort((a, b) => (b['v'] as num).compareTo(a['v'] as num));
    return <String, dynamic>{
      'n': n,
      'sub': sub,
      'net': net,
      'cash': cash,
      'card': card,
      'disc': sub - net,
      'cost': cost,
      'profit': net - cost,
      'prods': pl,
      'ws': wl,
      'noCost': pl.where((e) => (e['cost'] as num) == 0).length,
    };
  }

  // ───────────── نسخ احتياطي واسترجاع ─────────────
  String backupText() => jsonEncode({'v': 1, 'data': d, 'sales': sales});

  /// يعيد null عند النجاح أو رسالة الخطأ
  String? restore(String txt) {
    try {
      final j = jsonDecode(txt) as Map;
      final data = Map<String, dynamic>.from(j['data'] as Map);
      for (final k in ['shop', 'cats', 'items', 'users', 'orders']) {
        if (!data.containsKey(k)) return 'النص غير صالح (ينقصه: $k)';
      }
      final sl = <Map<String, dynamic>>[
        for (final s in (j['sales'] as List? ?? [])) Map<String, dynamic>.from(s as Map)
      ];
      d = data;
      sales
        ..clear()
        ..addAll(sl);
      _salesF!.writeAsStringSync(sales.map((s) => '${jsonEncode(s)}\n').join(), flush: true);
      changed(now: true);
      return null;
    } catch (e) {
      return 'النص غير صالح';
    }
  }
}
