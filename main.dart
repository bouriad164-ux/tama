import 'package:flutter/material.dart';
import 'app.dart'; 
import 'theme.dart'; 
import 'screens_start.dart'; // لشاشات البداية (Setup, Connect, Login)
import 'screens_home.dart';  // <--- هذا هو السطر الأهم لربط شاشتك الرئيسية

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  app.boot();
  runApp(const TamaApp()); 
}

class TamaApp extends StatelessWidget {
  const TamaApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tama',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: C.bg, 
        appBarTheme: const AppBarTheme(backgroundColor: C.card),
      ),
      home: AnimatedBuilder(
        animation: app,
        builder: (context, _) {
          
          // 1. شاشة التحميل
          if (!app.booted) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }

          // 2. شاشة اختيار نوع الجهاز
          if (app.mode == null) {
            return const SetupScreen();
          }

          // 3. شاشة الاتصال (للنادل)
          if (app.mode == 'client' && !app.connected) {
            return const ConnectScreen();
          }

          // 4. شاشة تسجيل الدخول
          if (app.user == null) {
            return const LoginScreen();
          }

          // 5. الشاشة الرئيسية (تم ربطها بنجاح)
          return const HomeScreen(); 
        },
      ),
    );
  }
}