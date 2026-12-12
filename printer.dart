import 'dart:io';

/// طباعة مباشرة على طابعة حرارية (Epson TM-T88V) عبر الشبكة، المنفذ 9100
class Printer {
  // الحروف الفرنسية في صفحة الرموز PC858
  static const _map = <int, int>{
    0xE9: 0x82, 0xE8: 0x8A, 0xEA: 0x88, 0xEB: 0x89,
    0xE0: 0x85, 0xE2: 0x83, 0xE4: 0x84, 0xE7: 0x87,
    0xF4: 0x93, 0xF6: 0x94, 0xFB: 0x96, 0xF9: 0x97,
    0xFC: 0x81, 0xEE: 0x8C, 0xEF: 0x8B,
    0xC9: 0x90, 0xC0: 0xB7, 0xC8: 0xD4, 0xCA: 0xD2, 0xC7: 0x80,
    0xB0: 0xF8, 0x20AC: 0xD5,
  };

  static List<int> _enc(String s) {
    final out = <int>[];
    for (final r in s.runes) {
      if (r < 128) {
        out.add(r);
      } else if (_map.containsKey(r)) {
        out.add(_map[r]!);
      } else {
        out.add(0x3F); // ?
      }
    }
    return out;
  }

  /// يرجع null عند النجاح، أو رسالة الخطأ
  static Future<String?> printText(String ip, String text) async {
    Socket? s;
    try {
      final lines = text.split('\n');
      final b = <int>[];
      b.addAll([0x1B, 0x40]); // تهيئة
      b.addAll([0x1B, 0x74, 19]); // PC858
      // السطر الأول: وسط، عريض، حجم مضاعف
      b.addAll([0x1B, 0x61, 1, 0x1B, 0x45, 1, 0x1D, 0x21, 0x11]);
      b.addAll(_enc(lines.first));
      b.add(0x0A);
      b.addAll([0x1D, 0x21, 0x00, 0x1B, 0x45, 0, 0x1B, 0x61, 0]);
      for (var i = 1; i < lines.length; i++) {
        b.addAll(_enc(lines[i]));
        b.add(0x0A);
      }
      b.addAll([0x1B, 0x64, 4]); // تغذية 4 أسطر
      b.addAll([0x1D, 0x56, 0x42, 0x00]); // قص
      s = await Socket.connect(ip, 9100, timeout: const Duration(seconds: 4));
      s.add(b);
      await s.flush();
      await s.close();
      return null;
    } on SocketException {
      return 'تعذّر الاتصال بالطابعة ($ip)';
    } catch (e) {
      return 'خطأ في الطباعة: $e';
    } finally {
      s?.destroy();
    }
  }
}
