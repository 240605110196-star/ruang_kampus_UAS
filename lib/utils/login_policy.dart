import 'dart:math' as math;

import '../config/app_config.dart';

/// Aturan jeda login setelah gagal berulang.
/// Ini hanya lapisan kenyamanan di sisi aplikasi. Perlindungan utama tetap
/// berasal dari pembatasan laju (rate limit) Firebase Authentication di server.
class LoginPolicy {
  LoginPolicy._();

  /// Durasi jeda setelah [failures] kegagalan berturut-turut, atau null bila belum perlu.
  static Duration? lockFor(int failures) {
    if (failures < AppConfig.loginFailuresBeforeLock) return null;
    final index = math.min(failures - AppConfig.loginFailuresBeforeLock, AppConfig.loginLockSeconds.length - 1);
    return Duration(seconds: AppConfig.loginLockSeconds[index]);
  }

  static String formatRemaining(Duration duration) {
    final total = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final minutes = total ~/ 60;
    final seconds = total % 60;
    if (minutes == 0) return '$seconds detik';
    return '$minutes menit ${seconds.toString().padLeft(2, '0')} detik';
  }
}
