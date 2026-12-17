import 'auth_service.dart';
import 'notification_service.dart';
import 'profile_service.dart';
import 'user_data_store.dart';
import 'user_session.dart';

/// Operasi tingkat akun yang melibatkan beberapa layanan sekaligus.
class AccountService {
  AccountService._();

  /// Keluar: batalkan pengingat dan kosongkan state pribadi agar tidak terbawa ke akun lain.
  static Future<void> logout() async {
    try {
      await NotificationService.instance.cancelAll();
    } catch (_) {}
    UserSession.instance.clear();
    await AuthService.instance.signOut();
  }

  /// Menghapus akun beserta seluruh data pribadi (profil dan semua subkoleksi).
  /// Urutan penting: verifikasi password -> hapus data (selagi masih login) -> hapus akun.
  static Future<AuthResult> deleteAccount(String password) async {
    final reauth = await AuthService.instance.reauthenticate(password);
    if (!reauth.ok) return reauth;
    try {
      await NotificationService.instance.cancelAll();
      await UserDataStore.deleteAllPersonalData();
      await ProfileService.deleteProfileDocument();
    } catch (_) {
      return const AuthResult.failure(
        'Data akun belum dapat dihapus seluruhnya. Periksa koneksi internet lalu coba lagi.',
      );
    }
    final result = await AuthService.instance.deleteAuthUser();
    if (result.ok) UserSession.instance.clear();
    return result;
  }
}
