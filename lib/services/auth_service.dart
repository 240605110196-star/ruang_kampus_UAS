import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';
import '../utils/login_policy.dart';
import 'login_throttle.dart';

/// Hasil operasi autentikasi dengan pesan yang aman ditampilkan ke pengguna.
class AuthResult {
  final bool ok;
  final String message;
  final Duration? lockRemaining;
  final User? user;

  const AuthResult.success({this.message = '', this.user})
      : ok = true,
        lockRemaining = null;

  const AuthResult.failure(this.message, {this.lockRemaining})
      : ok = false,
        user = null;
}

/// Pembungkus Firebase Authentication.
/// Password tidak pernah disimpan di aplikasi, Firestore, maupun SharedPreferences.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  bool _firebaseReady = false;
  String? initError;

  /// True jika pengguna memilih mode lokal karena Firebase belum dikonfigurasi.
  bool localMode = false;

  /// Dinaikkan setiap kali status akun perlu dievaluasi ulang (mis. setelah verifikasi email).
  final ValueNotifier<int> authRefresh = ValueNotifier<int>(0);

  bool get firebaseReady => _firebaseReady;

  Future<void> initialize() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      }
      _firebaseReady = true;
      initError = null;
    } catch (error) {
      _firebaseReady = false;
      initError = error.toString();
      debugPrint('Firebase belum siap: $error');
    }
  }

  FirebaseAuth get _auth => FirebaseAuth.instance;

  User? get currentUser => _firebaseReady ? _auth.currentUser : null;
  String? get uid => currentUser?.uid;
  String get email => currentUser?.email ?? '';

  Stream<User?> userChanges() => _firebaseReady ? _auth.userChanges() : const Stream<User?>.empty();

  void notifyChanged() => authRefresh.value++;

  // ------------------------------------------------------------- Login

  Future<AuthResult> signIn(String email, String password) async {
    final locked = await LoginThrottle.remaining();
    if (locked != null) {
      return AuthResult.failure(
        'Terlalu banyak percobaan. Coba lagi dalam ${LoginPolicy.formatRemaining(locked)}.',
        lockRemaining: locked,
      );
    }
    try {
      final credential = await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
      await LoginThrottle.reset();
      notifyChanged();
      return AuthResult.success(user: credential.user);
    } on FirebaseAuthException catch (error) {
      switch (error.code) {
        case 'network-request-failed':
          return const AuthResult.failure('Tidak dapat terhubung ke internet. Periksa koneksi lalu coba lagi.');
        case 'too-many-requests':
          return const AuthResult.failure('Terlalu banyak percobaan dari perangkat ini. Tunggu beberapa saat lalu coba lagi, atau gunakan "Lupa password".');
        case 'user-disabled':
          return const AuthResult.failure('Akun ini tidak dapat digunakan. Hubungi pengelola aplikasi.');
        case 'invalid-email':
          return const AuthResult.failure('Format email belum benar.');
        default:
          // Pesan sengaja sama untuk email tidak terdaftar maupun password salah.
          final lock = await LoginThrottle.recordFailure();
          if (lock != null) {
            return AuthResult.failure(
              'Email atau password tidak sesuai. Login dijeda ${LoginPolicy.formatRemaining(lock)}.',
              lockRemaining: lock,
            );
          }
          return const AuthResult.failure('Email atau password tidak sesuai.');
      }
    } catch (_) {
      return const AuthResult.failure('Login belum berhasil. Coba lagi beberapa saat lagi.');
    }
  }

  // --------------------------------------------------------- Registrasi

  Future<AuthResult> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
      final user = credential.user;
      if (user == null) return const AuthResult.failure('Registrasi belum berhasil. Coba lagi.');
      try {
        await user.updateDisplayName(displayName.trim());
      } catch (_) {}
      try {
        await user.sendEmailVerification();
      } catch (_) {}
      notifyChanged();
      return AuthResult.success(user: user);
    } on FirebaseAuthException catch (error) {
      switch (error.code) {
        case 'weak-password':
          return const AuthResult.failure('Password belum memenuhi persyaratan keamanan.');
        case 'invalid-email':
          return const AuthResult.failure('Format email belum benar.');
        case 'network-request-failed':
          return const AuthResult.failure('Tidak dapat terhubung ke internet. Periksa koneksi lalu coba lagi.');
        case 'operation-not-allowed':
          return const AuthResult.failure('Pendaftaran dengan email belum diaktifkan pada proyek Firebase ini.');
        default:
          // Termasuk email-already-in-use: pesan netral agar tidak membocorkan email terdaftar.
          return const AuthResult.failure(
            'Pendaftaran belum dapat diselesaikan dengan data tersebut. Jika kamu sudah pernah mendaftar, '
            'silakan masuk atau gunakan "Lupa password".',
          );
      }
    } catch (_) {
      return const AuthResult.failure('Registrasi belum berhasil. Coba lagi beberapa saat lagi.');
    }
  }

  // ---------------------------------------------------- Email & password

  Future<AuthResult> sendPasswordReset(String email) async {
    const neutral = AuthResult.success(
      message: 'Jika email tersebut terdaftar, tautan untuk mengatur ulang password sudah dikirim. Periksa juga folder spam.',
    );
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
      return neutral;
    } on FirebaseAuthException catch (error) {
      switch (error.code) {
        case 'invalid-email':
          return const AuthResult.failure('Format email belum benar.');
        case 'network-request-failed':
          return const AuthResult.failure('Tidak dapat terhubung ke internet. Periksa koneksi lalu coba lagi.');
        case 'too-many-requests':
          return const AuthResult.failure('Terlalu banyak permintaan. Coba lagi beberapa saat lagi.');
        default:
          return neutral;
      }
    } catch (_) {
      return const AuthResult.failure('Permintaan belum berhasil. Coba lagi beberapa saat lagi.');
    }
  }

  Future<AuthResult> resendVerification() async {
    final user = currentUser;
    if (user == null) return const AuthResult.failure('Sesi login berakhir. Silakan masuk lagi.');
    try {
      await user.sendEmailVerification();
      return const AuthResult.success(message: 'Email verifikasi dikirim ulang. Periksa kotak masuk dan folder spam.');
    } on FirebaseAuthException catch (error) {
      if (error.code == 'too-many-requests') {
        return const AuthResult.failure('Terlalu banyak permintaan. Tunggu beberapa menit sebelum mengirim ulang.');
      }
      if (error.code == 'network-request-failed') {
        return const AuthResult.failure('Tidak dapat terhubung ke internet.');
      }
      return const AuthResult.failure('Email verifikasi belum dapat dikirim. Coba lagi nanti.');
    } catch (_) {
      return const AuthResult.failure('Email verifikasi belum dapat dikirim. Coba lagi nanti.');
    }
  }

  /// Memuat ulang status akun (mis. untuk mengecek verifikasi email).
  Future<bool> refreshUser() async {
    final user = currentUser;
    if (user == null) return false;
    try {
      await user.reload();
      await currentUser?.getIdToken(true);
    } catch (_) {}
    notifyChanged();
    return currentUser?.emailVerified ?? false;
  }

  Future<AuthResult> reauthenticate(String password) async {
    final user = currentUser;
    final mail = user?.email;
    if (user == null || mail == null) return const AuthResult.failure('Sesi login berakhir. Silakan masuk lagi.');
    try {
      await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: mail, password: password));
      return const AuthResult.success();
    } on FirebaseAuthException catch (error) {
      if (error.code == 'network-request-failed') {
        return const AuthResult.failure('Tidak dapat terhubung ke internet. Periksa koneksi lalu coba lagi.');
      }
      if (error.code == 'too-many-requests') {
        return const AuthResult.failure('Terlalu banyak percobaan. Tunggu beberapa saat lalu coba lagi.');
      }
      return const AuthResult.failure('Password saat ini tidak sesuai.');
    } catch (_) {
      return const AuthResult.failure('Verifikasi password belum berhasil. Coba lagi.');
    }
  }

  Future<AuthResult> changePassword({required String currentPassword, required String newPassword}) async {
    final reauth = await reauthenticate(currentPassword);
    if (!reauth.ok) return reauth;
    try {
      await currentUser!.updatePassword(newPassword);
      return const AuthResult.success(message: 'Password berhasil diganti.');
    } on FirebaseAuthException catch (error) {
      if (error.code == 'weak-password') {
        return const AuthResult.failure('Password baru belum memenuhi persyaratan keamanan.');
      }
      if (error.code == 'network-request-failed') {
        return const AuthResult.failure('Tidak dapat terhubung ke internet. Periksa koneksi lalu coba lagi.');
      }
      return const AuthResult.failure('Password belum dapat diganti. Coba lagi nanti.');
    } catch (_) {
      return const AuthResult.failure('Password belum dapat diganti. Coba lagi nanti.');
    }
  }

  Future<void> updateDisplayName(String name) async {
    try {
      await currentUser?.updateDisplayName(name.trim());
    } catch (_) {}
  }

  // ------------------------------------------------------ Keluar & hapus

  Future<void> signOut() async {
    if (_firebaseReady) await _auth.signOut();
    notifyChanged();
  }

  /// Menghapus akun Firebase Authentication. Data Firestore harus sudah dibersihkan
  /// oleh pemanggil SEBELUM langkah ini (selagi pengguna masih login).
  Future<AuthResult> deleteAuthUser() async {
    try {
      await currentUser?.delete();
      notifyChanged();
      return const AuthResult.success();
    } on FirebaseAuthException catch (error) {
      if (error.code == 'requires-recent-login') {
        return const AuthResult.failure('Demi keamanan, masuk ulang lalu coba hapus akun lagi.');
      }
      return const AuthResult.failure('Akun belum dapat dihapus. Coba lagi nanti.');
    } catch (_) {
      return const AuthResult.failure('Akun belum dapat dihapus. Coba lagi nanti.');
    }
  }
}
