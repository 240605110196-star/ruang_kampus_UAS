import 'package:shared_preferences/shared_preferences.dart';

import '../utils/login_policy.dart';

/// Pencatat kegagalan login berturut-turut di perangkat ini.
/// Hanya menyimpan angka dan waktu, TIDAK menyimpan email maupun password.
/// Bukan mekanisme keamanan utama; Firebase Authentication tetap membatasi di server.
class LoginThrottle {
  LoginThrottle._();

  static const _failuresKey = 'ruangkampus_login_failures';
  static const _lockedUntilKey = 'ruangkampus_login_locked_until';
  static const _lastFailureKey = 'ruangkampus_login_last_failure';

  /// Setelah selang ini tanpa kegagalan baru, hitungan kegagalan dimulai dari nol lagi.
  static const Duration _decayAfter = Duration(hours: 1);

  /// Sisa waktu jeda, atau null bila login boleh dicoba.
  static Future<Duration?> remaining() async {
    final prefs = await SharedPreferences.getInstance();
    final until = prefs.getInt(_lockedUntilKey) ?? 0;
    final left = until - DateTime.now().millisecondsSinceEpoch;
    if (left <= 0) return null;
    return Duration(milliseconds: left);
  }

  /// Mencatat satu kegagalan. Mengembalikan durasi jeda baru bila berlaku.
  static Future<Duration?> recordFailure() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch;
    var failures = prefs.getInt(_failuresKey) ?? 0;
    final last = prefs.getInt(_lastFailureKey) ?? 0;
    if (last > 0 && now - last > _decayAfter.inMilliseconds) failures = 0;
    failures += 1;
    await prefs.setInt(_failuresKey, failures);
    await prefs.setInt(_lastFailureKey, now);
    final lock = LoginPolicy.lockFor(failures);
    if (lock != null) {
      await prefs.setInt(_lockedUntilKey, now + lock.inMilliseconds);
    }
    return lock;
  }

  static Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_failuresKey);
    await prefs.remove(_lockedUntilKey);
    await prefs.remove(_lastFailureKey);
  }
}
