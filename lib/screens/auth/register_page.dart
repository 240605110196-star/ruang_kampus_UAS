import 'dart:convert';

import 'package:flutter/material.dart';

import '../../config/app_config.dart';
import '../../models/user_profile.dart';
import '../../services/auth_service.dart';
import '../../services/photo_service.dart';
import '../../services/profile_service.dart';
import '../../utils/password_policy.dart';
import 'auth_widgets.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _facultyController = TextEditingController();
  final _programController = TextEditingController();

  int? _semester;
  int? _entryYear;
  final Set<String> _interests = {};
  String _photoBase64 = '';

  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _facultyController.dispose();
    _programController.dispose();
    super.dispose();
  }

  bool get _nameValid => _nameController.text.trim().length >= 2;
  bool get _emailValid => kEmailPattern.hasMatch(_emailController.text.trim());
  bool get _passwordValid => PasswordPolicy.isValid(_passwordController.text);
  bool get _confirmValid => _confirmController.text.isNotEmpty && _confirmController.text == _passwordController.text;
  bool get _canSubmit => !_loading && _nameValid && _emailValid && _passwordValid && _confirmValid;

  Future<void> _pickPhoto() async {
    final result = await PhotoService.pickProfilePhoto();
    if (!mounted) return;
    if (result.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.error!)));
    } else if (result.base64 != null) {
      setState(() => _photoBase64 = result.base64!);
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate() || !_canSubmit) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await AuthService.instance.register(
      email: _emailController.text,
      password: _passwordController.text,
      displayName: _nameController.text,
    );
    if (!mounted) return;
    if (!result.ok || result.user == null) {
      setState(() {
        _loading = false;
        _error = result.message;
      });
      return;
    }
    // Profil dibuat dengan UID sebagai ID dokumen. Bila gagal (mis. offline), akan dibuat otomatis saat pertama masuk.
    try {
      await ProfileService.create(UserProfile(
        uid: result.user!.uid,
        displayName: _nameController.text.trim(),
        email: _emailController.text.trim(),
        faculty: _facultyController.text.trim(),
        studyProgram: _programController.text.trim(),
        semester: _semester,
        entryYear: _entryYear,
        interests: _interests.toList(),
        photoData: _photoBase64,
      ));
    } catch (_) {}
    if (!mounted) return;
    setState(() => _loading = false);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final currentYear = DateTime.now().year;
    final entryYears = [for (var year = currentYear; year >= currentYear - 12; year--) year];
    final password = _passwordController.text;

    return AuthShell(
      showBack: true,
      title: 'Buat akun',
      subtitle: 'Cukup nama, email, dan password. Data lain bersifat opsional.',
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _nameController,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              enabled: !_loading,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Nama tampilan / panggilan', prefixIcon: Icon(Icons.person_outline)),
              validator: (value) {
                final text = (value ?? '').trim();
                if (text.isEmpty) return 'Nama harus diisi.';
                if (text.length < 2) return 'Nama minimal 2 karakter.';
                if (text.length > 60) return 'Nama maksimal 60 karakter.';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              enabled: !_loading,
              onChanged: (_) => setState(() {}),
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
              onChanged: (_) => setState(() {}),
              validator: (value) => (value == null || value.isEmpty) ? 'Password harus diisi.' : null,
            ),
            const SizedBox(height: 10),
            PasswordRequirements(password: password),
            const SizedBox(height: 12),
            PasswordField(
              controller: _confirmController,
              label: 'Konfirmasi password',
              enabled: !_loading,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              validator: (value) {
                if (value == null || value.isEmpty) return 'Konfirmasi password harus diisi.';
                if (value != _passwordController.text) return 'Konfirmasi password tidak sama dengan password.';
                return null;
              },
            ),
            const SizedBox(height: 8),
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 8),
                title: const Text('Data tambahan (opsional)', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Boleh dikosongkan dan dilengkapi nanti di profil.', style: TextStyle(fontSize: 12)),
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 30,
                        backgroundColor: const Color(0xFFE7EEFF),
                        backgroundImage: _photoBase64.isEmpty ? null : MemoryImage(base64Decode(_photoBase64)),
                        child: _photoBase64.isEmpty ? const Icon(Icons.person, color: kBrandBlue) : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _loading ? null : _pickPhoto,
                              icon: const Icon(Icons.photo_outlined, size: 18),
                              label: Text(_photoBase64.isEmpty ? 'Pilih foto' : 'Ganti foto'),
                            ),
                            if (_photoBase64.isNotEmpty)
                              TextButton(onPressed: () => setState(() => _photoBase64 = ''), child: const Text('Hapus')),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _facultyController,
                    textInputAction: TextInputAction.next,
                    enabled: !_loading,
                    decoration: const InputDecoration(labelText: 'Fakultas'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _programController,
                    textInputAction: TextInputAction.next,
                    enabled: !_loading,
                    decoration: const InputDecoration(labelText: 'Program studi'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int?>(
                          isExpanded: true,
                          value: _semester,
                          decoration: const InputDecoration(labelText: 'Semester'),
                          items: [
                            const DropdownMenuItem<int?>(value: null, child: Text('Tidak diisi')),
                            for (var i = 1; i <= 14; i++) DropdownMenuItem<int?>(value: i, child: Text('Semester $i')),
                          ],
                          onChanged: _loading ? null : (value) => setState(() => _semester = value),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<int?>(
                          isExpanded: true,
                          value: _entryYear,
                          decoration: const InputDecoration(labelText: 'Angkatan'),
                          items: [
                            const DropdownMenuItem<int?>(value: null, child: Text('Tidak diisi')),
                            for (final year in entryYears) DropdownMenuItem<int?>(value: year, child: Text('$year')),
                          ],
                          onChanged: _loading ? null : (value) => setState(() => _entryYear = value),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Align(alignment: Alignment.centerLeft, child: Text('Minat kegiatan', style: TextStyle(fontWeight: FontWeight.w600))),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final interest in AppConfig.interestOptions)
                          FilterChip(
                            label: Text(interest),
                            selected: _interests.contains(interest),
                            onSelected: _loading
                                ? null
                                : (selected) => setState(() {
                                      if (selected) {
                                        _interests.add(interest);
                                      } else {
                                        _interests.remove(interest);
                                      }
                                    }),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (_error != null) ...[
              InlineMessage(message: _error!),
              const SizedBox(height: 12),
            ],
            FilledButton(
              onPressed: _canSubmit ? _submit : null,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              child: _loading
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)),
                        SizedBox(width: 12),
                        Text('Membuat akun...'),
                      ],
                    )
                  : const Text('Daftar'),
            ),
            if (!_canSubmit && !_loading) ...[
              const SizedBox(height: 8),
              Text(
                'Tombol daftar aktif setelah nama, email, dan password memenuhi semua persyaratan, dan konfirmasi password sama persis.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11.5, color: Colors.black45),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
