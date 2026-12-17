import 'dart:async';

import 'package:flutter/material.dart';

import '../../config/app_config.dart';
import '../../services/account_service.dart';
import '../../services/auth_service.dart';
import 'auth_widgets.dart';

class VerifyEmailPage extends StatefulWidget {
  const VerifyEmailPage({super.key});

  @override
  State<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends State<VerifyEmailPage> {
  Timer? _pollTimer;
  Timer? _cooldownTimer;
  int _cooldown = 0;
  bool _checking = false;
  bool _sending = false;
  String? _message;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    // Cek otomatis berkala: begitu email diverifikasi, aplikasi langsung masuk.
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) => AuthService.instance.refreshUser());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _message = null;
    });
    final verified = await AuthService.instance.refreshUser();
    if (!mounted) return;
    setState(() {
      _checking = false;
      if (!verified) {
        _isError = true;
        _message = 'Email belum terverifikasi. Buka tautan di email lalu coba lagi.';
      }
    });
  }

  Future<void> _resend() async {
    if (_cooldown > 0 || _sending) return;
    setState(() {
      _sending = true;
      _message = null;
    });
    final result = await AuthService.instance.resendVerification();
    if (!mounted) return;
    setState(() {
      _sending = false;
      _isError = !result.ok;
      _message = result.message;
      if (result.ok) _startCooldown();
    });
  }

  void _startCooldown() {
    _cooldown = AppConfig.resendVerificationCooldownSeconds;
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _cooldown--);
      if (_cooldown <= 0) timer.cancel();
    });
  }

  Future<void> _logout() async {
    await AccountService.logout();
  }

  @override
  Widget build(BuildContext context) {
    final email = AuthService.instance.email;
    return AuthShell(
      title: 'Verifikasi email',
      subtitle: 'Kami mengirim tautan verifikasi ke $email. Buka email tersebut (cek juga folder spam) lalu ketuk tautannya.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_message != null) ...[
            InlineMessage(message: _message!, isError: _isError),
            const SizedBox(height: 14),
          ],
          FilledButton.icon(
            onPressed: _checking ? null : _check,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            icon: _checking
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                : const Icon(Icons.verified_outlined),
            label: const Text('Saya sudah verifikasi'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: (_cooldown > 0 || _sending) ? null : _resend,
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            icon: const Icon(Icons.mail_outline),
            label: Text(_cooldown > 0 ? 'Kirim ulang email ($_cooldown dtk)' : 'Kirim ulang email verifikasi'),
          ),
          const SizedBox(height: 6),
          TextButton(onPressed: _logout, child: const Text('Keluar / gunakan akun lain')),
        ],
      ),
    );
  }
}
