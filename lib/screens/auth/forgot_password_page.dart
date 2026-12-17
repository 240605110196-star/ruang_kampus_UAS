import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import 'auth_widgets.dart';

class ForgotPasswordPage extends StatefulWidget {
  final String initialEmail;
  const ForgotPasswordPage({super.key, this.initialEmail = ''});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController = TextEditingController(text: widget.initialEmail);
  bool _loading = false;
  String? _message;
  bool _isError = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _message = null;
    });
    final result = await AuthService.instance.sendPasswordReset(_emailController.text);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _isError = !result.ok;
      _message = result.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      showBack: true,
      title: 'Lupa password',
      subtitle: 'Masukkan email akunmu. Kami akan mengirim tautan untuk mengatur ulang password.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              enabled: !_loading,
              onFieldSubmitted: (_) => _submit(),
              decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined)),
              validator: (value) {
                final text = (value ?? '').trim();
                if (text.isEmpty) return 'Email harus diisi.';
                if (!kEmailPattern.hasMatch(text)) return 'Format email belum benar.';
                return null;
              },
            ),
            const SizedBox(height: 14),
            if (_message != null) ...[
              InlineMessage(message: _message!, isError: _isError),
              const SizedBox(height: 14),
            ],
            FilledButton(
              onPressed: _loading ? null : _submit,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              child: _loading
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : const Text('Kirim tautan pemulihan'),
            ),
            const SizedBox(height: 6),
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Kembali ke halaman masuk')),
          ],
        ),
      ),
    );
  }
}
