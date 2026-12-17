import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../services/login_throttle.dart';
import '../../services/user_session.dart';
import '../../utils/login_policy.dart';
import 'auth_widgets.dart';
import 'forgot_password_page.dart';
import 'register_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;
  String? _error;
  Duration? _lock;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Pastikan tidak ada sisa data akun sebelumnya pada sesi ini.
    WidgetsBinding.instance.addPostFrameCallback((_) => UserSession.instance.clear());
    _checkExistingLock();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _checkExistingLock() async {
    final remaining = await LoginThrottle.remaining();
    if (!mounted) return;
    _applyLock(remaining);
  }

  void _applyLock(Duration? remaining) {
    _timer?.cancel();
    setState(() => _lock = remaining);
    if (remaining == null) return;
    final until = DateTime.now().add(remaining);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final left = until.difference(DateTime.now());
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (left.inMilliseconds <= 0) {
        timer.cancel();
        setState(() => _lock = null);
      } else {
        setState(() => _lock = left);
      }
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (_lock != null || _loading) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await AuthService.instance.signIn(_emailController.text, _passwordController.text);
    if (!mounted) return;
    setState(() => _loading = false);
    if (!result.ok) {
      setState(() => _error = result.message);
      if (result.lockRemaining != null) _applyLock(result.lockRemaining);
    }
    // Jika berhasil, AuthGate otomatis berpindah ke halaman berikutnya.
  }

  @override
  Widget build(BuildContext context) {
    final locked = _lock != null;
    return AuthShell(
      title: 'Masuk',
      subtitle: 'Masuk untuk membuka jadwal, tugas, dan agenda pribadimu.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              enabled: !_loading,
              decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined)),
              validator: (value) {
                final text = (value ?? '').trim();
                if (text.isEmpty) return 'Email harus diisi.';
                if (!kEmailPattern.hasMatch(text)) return 'Format email belum benar.';
                return null;
              },
            ),
            const SizedBox(height: 12),
            PasswordField(
              controller: _passwordController,
              enabled: !_loading,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              validator: (value) => (value == null || value.isEmpty) ? 'Password harus diisi.' : null,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _loading
                    ? null
                    : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ForgotPasswordPage(initialEmail: _emailController.text.trim()))),
                child: const Text('Lupa password?'),
              ),
            ),
            if (locked) ...[
              InlineMessage(message: 'Terlalu banyak percobaan. Coba lagi dalam ${LoginPolicy.formatRemaining(_lock!)}.'),
              const SizedBox(height: 12),
            ] else if (_error != null) ...[
              InlineMessage(message: _error!),
              const SizedBox(height: 12),
            ],
            FilledButton(
              onPressed: (_loading || locked) ? null : _submit,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              child: _loading
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : const Text('Masuk'),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Belum punya akun?', style: TextStyle(color: Colors.black54)),
                TextButton(
                  onPressed: _loading ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RegisterPage())),
                  child: const Text('Daftar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
