import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_profile.dart';

/// Status sesi akun yang sedang aktif (profil + preferensi notifikasi).
/// Dibersihkan saat logout agar tidak terbawa ke akun lain.
class UserSession {
  UserSession._();
  static final UserSession instance = UserSession._();

  final ValueNotifier<UserProfile?> profile = ValueNotifier<UserProfile?>(null);

  NotificationPreferences get notificationPrefs =>
      profile.value?.notificationPreferences ?? const NotificationPreferences();

  String get displayName => profile.value?.displayName ?? '';

  void clear() => profile.value = null;
}

/// Pengaturan tampilan yang disimpan per perangkat (bukan data pribadi).
class DisplaySettings {
  DisplaySettings._();
  static final DisplaySettings instance = DisplaySettings._();

  static const _textScaleKey = 'ruangkampus_text_scale';
  static const List<double> scaleOptions = [0.9, 1.0, 1.15];

  final ValueNotifier<double> textScale = ValueNotifier<double>(1.0);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getDouble(_textScaleKey) ?? 1.0;
    textScale.value = scaleOptions.contains(value) ? value : 1.0;
  }

  Future<void> setTextScale(double value) async {
    textScale.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_textScaleKey, value);
  }
}
