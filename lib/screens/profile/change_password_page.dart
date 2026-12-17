import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../utils/password_policy.dart';
import '../auth/auth_widgets.dart';

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      !_busy &&
      _currentController.text.isNotEmpty &&
      PasswordPolicy.isValid(_newController.text) &&
      _confirmController.text == _newController.text;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || !_canSubmit) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await AuthService.instance.changePassword(
      currentPassword: _currentController.text,
      newPassword: _newController.text,
    );
    if (!mounted) return;
    if (result.ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
      Navigator.of(context).pop();
    } else {
      setState(() {
        _busy = false;
        _error = result.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ganti password', style: TextStyle(fontWeight: FontWeight.bold))),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            PasswordField(
              controller: _currentController,
              label: 'Password saat ini',
              enabled: !_busy,
              onChanged: (_) => setState(() {}),
              validator: (value) => (value == null || value.isEmpty) ? 'Password saat ini harus diisi.' : null,
            ),
            const SizedBox(height: 12),
            PasswordField(
              controller: _newController,
              label: 'Password baru',
              enabled: !_busy,
              onChanged: (_) => setState(() {}),
              validator: (value) => (value == null || value.isEmpty) ? 'Password baru harus diisi.' : null,
            ),
            const SizedBox(height: 10),
            PasswordRequirements(password: _newController.text),
            const SizedBox(height: 12),
            PasswordField(
              controller: _confirmController,
              label: 'Konfirmasi password baru',
              enabled: !_busy,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              validator: (value) {
                if (value == null || value.isEmpty) return 'Konfirmasi password harus diisi.';
                if (value != _newController.text) return 'Konfirmasi password tidak sama dengan password baru.';
                return null;
              },
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              InlineMessage(message: _error!),
              const SizedBox(height: 12),
            ],
            FilledButton(
              onPressed: _canSubmit ? _submit : null,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              child: _busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : const Text('Simpan password baru'),
            ),
          ],
        ),
      ),
    );
  }
}
