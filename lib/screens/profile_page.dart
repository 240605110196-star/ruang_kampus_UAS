import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/account_service.dart';
import '../services/auth_service.dart';
import '../services/photo_service.dart';
import '../services/profile_service.dart';
import '../services/user_session.dart';
import 'auth/auth_widgets.dart';
import 'local_profile_page.dart';
import 'profile/change_password_page.dart';
import 'profile/display_settings_page.dart';
import 'profile/edit_profile_page.dart';
import 'profile/notification_settings_page.dart';

/// Halaman profil mahasiswa. Bila Firebase belum dikonfigurasi, memakai halaman profil lokal lama.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (AuthService.instance.firebaseReady) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ProfileService.ensureProfile();
    } catch (_) {
      if (mounted) _error = 'Profil belum dapat dimuat. Periksa koneksi internet lalu coba lagi.';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _changePhoto(UserProfile profile) async {
    final result = await PhotoService.pickProfilePhoto();
    if (!mounted) return;
    if (result.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.error!)));
      return;
    }
    if (result.base64 == null) return;
    try {
      await ProfileService.update(profile.copyWith(photoData: result.base64));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Foto profil diperbarui.')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Foto belum dapat disimpan. Coba lagi.')));
    }
  }

  Future<void> _removePhoto(UserProfile profile) async {
    try {
      await ProfileService.update(profile.copyWith(photoData: '', photoUrl: ''));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Foto belum dapat dihapus. Coba lagi.')));
    }
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text('Kamu perlu masuk lagi untuk membuka data pribadi. Data tidak dihapus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Keluar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    await AccountService.logout();
  }

  Future<void> _confirmDelete() async {
    final deleted = await showDialog<bool>(context: context, barrierDismissible: false, builder: (_) => const _DeleteAccountDialog());
    if (deleted == true && mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!AuthService.instance.firebaseReady) return const LocalProfilePage();

    return Scaffold(
      appBar: AppBar(title: const Text('Profil', style: TextStyle(fontWeight: FontWeight.bold))),
      body: ValueListenableBuilder<UserProfile?>(
        valueListenable: UserSession.instance.profile,
        builder: (context, profile, _) {
          if (profile == null) {
            if (_loading) return const Center(child: CircularProgressIndicator());
            return _ErrorState(message: _error ?? 'Profil tidak ditemukan.', onRetry: _load);
          }
          return _buildContent(profile);
        },
      ),
    );
  }

  Widget _buildContent(UserProfile profile) {
    final verified = AuthService.instance.currentUser?.emailVerified ?? false;
    final photo = profile.photoData.isEmpty ? null : MemoryImage(base64Decode(profile.photoData));
    String show(String value) => value.isEmpty ? 'Belum diisi' : value;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [kBrandBlue, kBrandBlueLight], begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              CircleAvatar(
                radius: 46,
                backgroundColor: Colors.white,
                child: CircleAvatar(
                  radius: 43,
                  backgroundColor: const Color(0xFFE7EEFF),
                  backgroundImage: photo,
                  child: photo == null ? const Icon(Icons.person, size: 44, color: kBrandBlue) : null,
                ),
              ),
              const SizedBox(height: 12),
              Text(profile.displayName, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(profile.email, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(20)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(verified ? Icons.verified : Icons.error_outline, size: 14, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(verified ? 'Email terverifikasi' : 'Email belum terverifikasi', style: const TextStyle(color: Colors.white, fontSize: 11.5)),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () => _changePhoto(profile),
                    icon: const Icon(Icons.photo_camera_outlined, size: 18),
                    label: const Text('Ganti foto profil'),
                  ),
                  if (photo != null)
                    TextButton(
                      onPressed: () => _removePhoto(profile),
                      style: TextButton.styleFrom(foregroundColor: Colors.white),
                      child: const Text('Hapus foto'),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (profile.isEmptyOptional)
          Card(
            color: const Color(0xFFFFF7E6),
            child: ListTile(
              leading: const Icon(Icons.info_outline, color: Color(0xFFB7791F)),
              title: const Text('Profilmu belum lengkap'),
              subtitle: const Text('Fakultas, program studi, semester, angkatan, dan minat bersifat opsional.'),
              trailing: TextButton(onPressed: () => _openEdit(profile), child: const Text('Lengkapi')),
            ),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Data akademik', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                _InfoRow(label: 'Fakultas', value: show(profile.faculty)),
                _InfoRow(label: 'Program studi', value: show(profile.studyProgram)),
                _InfoRow(label: 'Semester', value: profile.semester == null ? 'Belum diisi' : '${profile.semester}'),
                _InfoRow(label: 'Tahun masuk', value: profile.entryYear == null ? 'Belum diisi' : '${profile.entryYear}'),
                const SizedBox(height: 10),
                const Text('Minat', style: TextStyle(fontSize: 12, color: Colors.black54)),
                const SizedBox(height: 6),
                if (profile.interests.isEmpty)
                  const Text('Belum memilih minat', style: TextStyle(color: Colors.black45))
                else
                  Wrap(spacing: 8, runSpacing: 4, children: [for (final item in profile.interests) Chip(label: Text(item), visualDensity: VisualDensity.compact)]),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        _ActionTile(icon: Icons.edit_outlined, title: 'Edit profil', onTap: () => _openEdit(profile)),
        _ActionTile(
          icon: Icons.lock_reset,
          title: 'Ganti password',
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ChangePasswordPage())),
        ),
        _ActionTile(
          icon: Icons.notifications_outlined,
          title: 'Pengaturan notifikasi',
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotificationSettingsPage())),
        ),
        _ActionTile(
          icon: Icons.text_fields,
          title: 'Pengaturan tampilan',
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DisplaySettingsPage())),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _confirmLogout,
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          icon: const Icon(Icons.logout),
          label: const Text('Keluar'),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: _confirmDelete,
          style: TextButton.styleFrom(foregroundColor: const Color(0xFFB83243)),
          icon: const Icon(Icons.delete_outline),
          label: const Text('Hapus akun dan semua data'),
        ),
      ],
    );
  }

  void _openEdit(UserProfile profile) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EditProfilePage(profile: profile)));
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final empty = value == 'Belum diisi';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 110, child: Text(label, style: const TextStyle(fontSize: 12.5, color: Colors.black54))),
          Expanded(child: Text(value, style: TextStyle(fontWeight: FontWeight.w600, color: empty ? Colors.black38 : Colors.black87))),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  const _ActionTile({required this.icon, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: Icon(icon, color: kBrandBlue),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      );
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 44, color: Colors.black38),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
            ],
          ),
        ),
      );
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _passwordController = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_passwordController.text.isEmpty) {
      setState(() => _error = 'Masukkan password untuk melanjutkan.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await AccountService.deleteAccount(_passwordController.text);
    if (!mounted) return;
    if (result.ok) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _busy = false;
        _error = result.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Hapus akun?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Akun beserta profil, jadwal kuliah, tugas, agenda event, dan hari libur pribadimu akan dihapus permanen dan tidak dapat dikembalikan.',
            ),
            const SizedBox(height: 14),
            PasswordField(controller: _passwordController, label: 'Password saat ini', enabled: !_busy, textInputAction: TextInputAction.done),
            if (_error != null) ...[
              const SizedBox(height: 10),
              InlineMessage(message: _error!),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Batal')),
        FilledButton(
          onPressed: _busy ? null : _delete,
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB83243)),
          child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)) : const Text('Hapus permanen'),
        ),
      ],
    );
  }
}
