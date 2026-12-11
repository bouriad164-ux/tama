import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'store.dart';
import 'theme.dart';

const kPort = 8765; // منفذ الخادم (WebSocket)
const kUdp = 45454; // منفذ البحث التلقائي

final app = AppCtl();

/// ينفّذ أمرا ويعرض رسالة الخطأ تلقائيا. يعيد true عند النجاح.
Future<bool> act(String a, [Map<String, dynamic> args = const {}, void Function(dynamic r)? ok]) async {
  try {
    final r = await app.call(a, args);
    ok?.call(r);
    return true;
  } catch (e) {
    toast('$e', err: true);
    return false;
  }
}

class AppCtl extends ChangeNotifier {
  final store = Store();
  bool booted = false;
  String? mode; // 'server' (جهاز الكاشير) | 'client' (جهاز النادل)
  String serverIp = '';
  bool ready = false; // البيانات جاهزة
  bool connected = false; // متصل بالكاشير (للنادل)
  String? user;
  String role = '';
  String? serverError;
  List<String> myIps = [];

  HttpServer? _http;
  RawDatagramSocket? _udp;
  final List<WebSocket> _socks = [];
  WebSocket? _ws;
  int _rid = 0;
  int _gen = 0;
  final Map<int, Completer<dynamic>> _pending = {};
  File? _cfg;

  bool get isServer => mode == 'server';
  bool get canAdmin => isServer && role == 'admin';
  bool get canReport => isServer && (role == 'admin' || role == 'cashier');

  // ───────────── الإقلاع ─────────────
  Future<void> boot() async {
    try {
      final dir = await appDir();
      _cfg = File('${dir.path}/tama_config.json');
      if (_cfg!.existsSync()) {
        final c = jsonDecode(_cfg!.readAsStringSync()) as Map;
        mode = c['mode'] as String?;
        serverIp = '${c['ip'] ?? ''}';
      }
      store.addListener(_onStore);
      if (mode != null) await _start();
    } catch (e) {
      serverError = '$e';
    }
    booted = true;
    notifyListeners();
  }

  void _saveCfg() {
    try {
      _cfg?.writeAsStringSync(jsonEncode({'mode': mode, 'ip': serverIp}));
    } catch (_) {}
  }

  void _onStore() {
    if (mode == 'server') _broadcast();
    notifyListeners();
  }

  Future<void> _start() async {
    if (mode == 'server') {
      serverError = null;
      await store.initServer();
      ready = true;
      connected = true;
      await _startServer();
    } else if (mode == 'client') {
      store.initClient();
      ready = false;
      _restartClient();
    }
    myIps = await _localIps();
  }

  Future<void> _stop() async {
    _gen++;
    try {
      _ws?.close();
    } catch (_) {}
    _ws = null;
    for (final w in List<WebSocket>.of(_socks)) {
      try {
        await w.close();
      } catch (_) {}
    }
    _socks.clear();
    try {
      await _http?.close(force: true);
    } catch (_) {}
    _http = null;
    _udp?.close();
    _udp = null;
    connected = false;
    ready = false;
    _failPending('تم إيقاف الاتصال');
  }

  Future<void> setMode(String m) async {
    await _stop();
    mode = m;
    user = null;
    role = '';
    _saveCfg();
    await _start();
    notifyListeners();
  }

  Future<void> resetMode() async {
    await _stop();
    mode = null;
    user = null;
    role = '';
    _saveCfg();
    notifyListeners();
  }

  Future<List<String>> _localIps() async {
    final r = <String>[];
    try {
      for (final i in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
        for (final a in i.addresses) {
          if (!a.isLoopback) r.add(a.address);
        }
      }
    } catch (_) {}
    return r;
  }

  // ───────────── الخادم (جهاز الكاشير) ─────────────
  Future<void> _startServer() async {
    try {
      _http = await HttpServer.bind(InternetAddress.anyIPv4, kPort, shared: true);
      _http!.listen(_onReq, onError: (_) {});
    } catch (e) {
      serverError = 'تعذّر تشغيل الخادم: $e';
    }
    try {
      final u = await RawDatagramSocket.bind(InternetAddress.anyIPv4, kUdp, reuseAddress: true);
      _udp = u;
      u.listen((e) {
        if (e == RawSocketEvent.read) {
          final dg = u.receive();
          if (dg != null && utf8.decode(dg.data, allowMalformed: true) == 'TAMA?') {
            u.send(utf8.encode('TAMA!$kPort'), dg.address, dg.port);
          }
        }
      });
    } catch (_) {}
  }

  Future<void> _onReq(HttpRequest r) async {
    if (r.uri.path == '/ws' && WebSocketTransformer.isUpgradeRequest(r)) {
      try {
        final ws = await WebSocketTransformer.upgrade(r);
        ws.pingInterval = const Duration(seconds: 10);
        _socks.add(ws);
        ws.add(jsonEncode({'t': 'state', 'd': store.snapshot()}));
        ws.listen(
          (m) => _onMsg(ws, m),
          onDone: () => _socks.remove(ws),
          onError: (_) => _socks.remove(ws),
          cancelOnError: true,
        );
      } catch (_) {}
    } else {
      r.response.statusCode = 404;
      r.response.close();
    }
  }

  void _onMsg(WebSocket ws, dynamic m) {
    try {
      final j = jsonDecode(m as String) as Map;
      final id = j['id'];
      try {
        final args = Map<String, dynamic>.from((j['args'] ?? {}) as Map);
        final r = store.handle('${j['a']}', args, '${j['by'] ?? ''}');
        ws.add(jsonEncode({'id': id, 'ok': true, 'r': r}));
      } on Err catch (e) {
        ws.add(jsonEncode({'id': id, 'ok': false, 'e': e.m}));
      } catch (e) {
        ws.add(jsonEncode({'id': id, 'ok': false, 'e': 'خطأ: $e'}));
      }
    } catch (_) {}
  }

  void _broadcast() {
    if (_socks.isEmpty) return;
    final s = jsonEncode({'t': 'state', 'd': store.snapshot()});
    for (final w in List<WebSocket>.of(_socks)) {
      try {
        w.add(s);
      } catch (_) {}
    }
  }

  // ───────────── العميل (هاتف النادل) ─────────────
  void connectTo(String ip) {
    serverIp = ip.trim();
    _saveCfg();
    _restartClient();
    notifyListeners();
  }

  void _restartClient() {
    _gen++;
    try {
      _ws?.close();
    } catch (_) {}
    _connectLoop(_gen);
  }

  Future<void> _connectLoop(int g) async {
    while (g == _gen && mode == 'client') {
      if (serverIp.isNotEmpty) {
        try {
          final ws = await WebSocket.connect('ws://$serverIp:$kPort/ws').timeout(const Duration(seconds: 4));
          if (g != _gen) {
            ws.close();
            return;
          }
          ws.pingInterval = const Duration(seconds: 8);
          _ws = ws;
          final done = Completer<void>();
          ws.listen(
            _onServerMsg,
            onDone: () {
              if (!done.isCompleted) done.complete();
            },
            onError: (_) {
              if (!done.isCompleted) done.complete();
            },
            cancelOnError: true,
          );
          connected = true;
          notifyListeners();
          await done.future;
        } catch (_) {}
        if (g == _gen) {
          _ws = null;
          connected = false;
          _failPending('انقطع الاتصال بالكاشير');
          notifyListeners();
        }
      }
      await Future.delayed(const Duration(seconds: 3));
    }
  }

  void _onServerMsg(dynamic m) {
    try {
      final j = jsonDecode(m as String) as Map;
      if (j['t'] == 'state') {
        ready = true;
        store.applySnapshot(j['d'] as Map);
      } else if (j['id'] != null) {
        final c = _pending.remove(j['id']);
        if (c == null) return;
        if (j['ok'] == true) {
          c.complete(j['r']);
        } else {
          c.completeError(Err('${j['e']}'));
        }
      }
    } catch (_) {}
  }

  void _failPending(String msg) {
    for (final c in _pending.values) {
      if (!c.isCompleted) c.completeError(Err(msg));
    }
    _pending.clear();
  }

  /// بحث تلقائي عن جهاز الكاشير في الشبكة
  Future<String?> discover() async {
    RawDatagramSocket? s;
    try {
      s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      s.broadcastEnabled = true;
      final sock = s;
      final c = Completer<String?>();
      sock.listen((e) {
        if (e == RawSocketEvent.read) {
          final dg = sock.receive();
          if (dg != null && utf8.decode(dg.data, allowMalformed: true).startsWith('TAMA!') && !c.isCompleted) {
            c.complete(dg.address.address);
          }
        }
      });
      final msg = utf8.encode('TAMA?');
      final targets = <String>{'255.255.255.255'};
      for (final ip in await _localIps()) {
        final p = ip.split('.');
        if (p.length == 4) targets.add('${p[0]}.${p[1]}.${p[2]}.255');
      }
      for (var i = 0; i < 2; i++) {
        for (final t in targets) {
          sock.send(msg, InternetAddress(t), kUdp);
        }
        await Future.delayed(const Duration(milliseconds: 300));
      }
      return await c.future.timeout(const Duration(seconds: 3), onTimeout: () => null);
    } catch (_) {
      return null;
    } finally {
      s?.close();
    }
  }

  // ───────────── الأوامر ─────────────
  Future<dynamic> call(String a, [Map<String, dynamic> args = const {}]) async {
    if (mode == 'server') {
      return store.handle(a, args, user ?? '');
    }
    final ws = _ws;
    if (ws == null || !connected) throw Err('غير متصل بالكاشير');
    final id = ++_rid;
    final c = Completer<dynamic>();
    _pending[id] = c;
    try {
      ws.add(jsonEncode({'id': id, 'a': a, 'args': args, 'by': user ?? ''}));
    } catch (_) {
      _pending.remove(id);
      throw Err('تعذّر الإرسال');
    }
    return c.future.timeout(const Duration(seconds: 8), onTimeout: () {
      _pending.remove(id);
      throw Err('انتهت مهلة الاتصال');
    });
  }

  /// 0 = خطأ، 1 = نجاح، 2 = نجاح لكن الرقم السري افتراضي
  Future<int> login(String name, String pin) async {
    final r = await call('login', {'name': name, 'pin': pin}) as Map;
    if (r['ok'] != true) return 0;
    user = name;
    role = '${r['role']}';
    notifyListeners();
    return r['weak'] == true ? 2 : 1;
  }

  void logout() {
    user = null;
    role = '';
    notifyListeners();
  }

  void renamedSelf(String n) {
    user = n;
    notifyListeners();
  }
}
