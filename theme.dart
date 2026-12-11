import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

final messengerKey = GlobalKey<ScaffoldMessengerState>();

/// الهوية اللونية: أزرق رمادي داكن + فيروزي
class C {
  static const bg = Color(0xFF1B2430);
  static const card = Color(0xFF243142);
  static const card2 = Color(0xFF2D3D52);
  static const accent = Color(0xFF26C6B0);
  static const onAccent = Color(0xFF04201B);
  static const text = Color(0xFFE6EDF3);
  static const sub = Color(0xFF9FB0C3);
  static const free = Color(0xFF3FAE8C);
  static const busy = Color(0xFFE8A04C);
  static const bill = Color(0xFFE5655F);
}

ThemeData appTheme() {
  const scheme = ColorScheme.dark(
    primary: C.accent,
    onPrimary: C.onAccent,
    secondary: C.accent,
    onSecondary: C.onAccent,
    surface: C.card,
    onSurface: C.text,
    error: C.bill,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: C.bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: C.bg,
      foregroundColor: C.text,
      elevation: 0,
      centerTitle: true,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: C.accent,
        foregroundColor: C.onAccent,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
        shape: shape,
        textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: C.accent,
        side: const BorderSide(color: C.accent),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
        shape: shape,
        textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: C.accent)),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: C.accent,
      foregroundColor: C.onAccent,
    ),
    dividerColor: Colors.white12,
  );
}

InputDecoration deco(String label, {String? hint}) => InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: C.card2,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
    );

void toast(String m, {bool err = false}) {
  final s = messengerKey.currentState;
  if (s == null) return;
  s.hideCurrentSnackBar();
  s.showSnackBar(SnackBar(
    content: Text(m),
    backgroundColor: err ? C.bill : C.card2,
    behavior: SnackBarBehavior.floating,
  ));
}

Future<bool> confirmDlg(BuildContext c, String msg) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (d) => AlertDialog(
      backgroundColor: C.card,
      content: Text(msg),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
        ElevatedButton(onPressed: () => Navigator.pop(d, true), child: const Text('تأكيد')),
      ],
    ),
  );
  return r == true;
}

Future<String?> askText(BuildContext c, String title, {String initial = ''}) async {
  final t = TextEditingController(text: initial);
  final r = await showDialog<String>(
    context: c,
    builder: (d) => AlertDialog(
      backgroundColor: C.card,
      title: Text(title),
      content: TextField(controller: t, autofocus: true, decoration: deco('الاسم')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
        ElevatedButton(onPressed: () => Navigator.pop(d, t.text.trim()), child: const Text('حفظ')),
      ],
    ),
  );
  return (r == null || r.isEmpty) ? null : r;
}

/// نافذة تعرض نصا (فاتورة / تذكرة / تقرير) مع زر نسخ
Future<void> showText(BuildContext c, String title, String text, {bool rtl = false}) {
  return showDialog(
    context: c,
    builder: (d) => AlertDialog(
      backgroundColor: C.card,
      title: Text(title),
      content: SingleChildScrollView(
        child: Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: Text(text, style: TextStyle(fontFamily: rtl ? null : 'monospace', fontSize: 13, height: 1.4)),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: text));
            toast('تم النسخ — يمكنك لصقه في واتساب');
          },
          child: const Text('نسخ'),
        ),
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('تم')),
      ],
    ),
  );
}

Widget banner(String text, Color color) => Container(
      width: double.infinity,
      color: color,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      child: Text(text, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
    );
