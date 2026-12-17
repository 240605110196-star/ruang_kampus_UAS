import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import 'auth_widgets.dart';

/// Ditampilkan bila Firebase belum dikonfigurasi pada proyek ini.
/// Tidak ada kredensial yang dibuat otomatis; pemilik proyek harus menjalankan konfigurasi sendiri.
class FirebaseSetupPage extends StatelessWidget {
  final VoidCallback onContinueLocal;
  final VoidCallback onRetry;

  const FirebaseSetupPage({super.key, required this.onContinueLocal, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      title: 'Firebase belum dikonfigurasi',
      subtitle: 'Fitur akun (registrasi, login, profil, dan data per akun) membutuhkan proyek Firebase milikmu.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Langkah singkat:', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          const Text(
            '1. Buat proyek di console.firebase.google.com, aktifkan Authentication (Email/Password) dan Cloud Firestore.\n'
            '2. Di terminal proyek jalankan:\n'
            '    dart pub global activate flutterfire_cli\n'
            '    flutterfire configure --platforms=android\n'
            '3. Salin isi file firestore.rules di folder proyek ke tab Rules Cloud Firestore, lalu Publish.\n'
            '4. Jalankan ulang aplikasi.\n\n'
            'Panduan lengkap ada di docs/FIREBASE_SETUP.md.',
            style: TextStyle(fontSize: 13, height: 1.45),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: onRetry,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            child: const Text('Coba lagi'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: onContinueLocal,
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            child: const Text('Lanjutkan tanpa akun (mode lokal)'),
          ),
          const SizedBox(height: 6),
          const Text(
            'Mode lokal menyimpan data di perangkat ini saja, tanpa login. Fitur akun belum tersedia pada mode ini.',
            style: TextStyle(fontSize: 11.5, color: Colors.black45),
            textAlign: TextAlign.center,
          ),
          if (AuthService.instance.initError != null)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Detail teknis', style: TextStyle(fontSize: 12)),
                children: [SelectableText(AuthService.instance.initError!, style: const TextStyle(fontSize: 11, color: Colors.black54))],
              ),
            ),
        ],
      ),
    );
  }
}
