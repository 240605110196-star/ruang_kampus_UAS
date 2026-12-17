import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'screens/auth/auth_gate.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';
import 'services/user_session.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);
  // Firebase: bila belum dikonfigurasi (lib/firebase_options.dart masih placeholder),
  // aplikasi menampilkan panduan konfigurasi dan tetap dapat dijalankan dalam mode lokal.
  await AuthService.instance.initialize();
  await DisplaySettings.instance.load();
  try {
    await NotificationService.instance.initialize();
    // Penjadwalan ulang pengingat dilakukan setelah akun masuk (lihat AppShell),
    // supaya pengingat tidak bercampur antar akun.
  } catch (error) {
    debugPrint('Notifikasi belum dapat diinisialisasi: $error');
  }
  runApp(const RuangKampusApp());
}

class RuangKampusApp extends StatelessWidget {
  const RuangKampusApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF315CCB);
    return MaterialApp(
      title: 'RuangKampus',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
        scaffoldBackgroundColor: const Color(0xFFF5F7FC),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF5F7FC),
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
        ),
        cardColor: Colors.white,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE0E5EF)),
          ),
        ),
      ),
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => ValueListenableBuilder<double>(
        valueListenable: DisplaySettings.instance.textScale,
        builder: (context, scale, _) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(textScaler: TextScaler.linear(media.textScaler.scale(1.0) * scale)),
            child: child ?? const SizedBox.shrink(),
          );
        },
      ),
      home: const AuthGate(),
    );
  }
}
