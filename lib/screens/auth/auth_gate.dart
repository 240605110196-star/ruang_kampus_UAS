import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../app_shell.dart';
import 'firebase_setup_page.dart';
import 'login_page.dart';
import 'verify_email_page.dart';

/// Penentu halaman awal: setup Firebase -> login -> verifikasi email -> aplikasi.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  @override
  Widget build(BuildContext context) {
    final auth = AuthService.instance;

    if (!auth.firebaseReady) {
      if (auth.localMode) return const AppShell(key: ValueKey('local-mode'));
      return FirebaseSetupPage(
        onContinueLocal: () => setState(() => auth.localMode = true),
        onRetry: () async {
          await auth.initialize();
          if (mounted) setState(() {});
        },
      );
    }

    return ValueListenableBuilder<int>(
      valueListenable: auth.authRefresh,
      builder: (context, refreshCount, child) {
        return StreamBuilder<User?>(
          stream: auth.userChanges(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            }
            final user = auth.currentUser;
            if (user == null) return const LoginPage();
            if (!user.emailVerified) return const VerifyEmailPage();
            // Kunci berdasarkan UID: berganti akun membuat seluruh state halaman dibuat ulang.
            return AppShell(key: ValueKey(user.uid));
          },
        );
      },
    );
  }
}
