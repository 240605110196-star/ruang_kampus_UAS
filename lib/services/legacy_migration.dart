import 'package:shared_preferences/shared_preferences.dart';

import '../models/course.dart';
import '../models/holiday_entry.dart';
import '../models/task_item.dart';
import 'auth_service.dart';
import 'local_storage.dart';

/// Mengimpor data lama (SharedPreferences, dari sebelum ada akun) ke akun yang sedang login.
class LegacyMigration {
  LegacyMigration._();

  static String _doneKey(String uid) => 'ruangkampus_legacy_prompt_done_$uid';

  /// True bila perlu menawarkan impor: ada data lama dan akun ini belum memutuskan.
  static Future<bool> shouldPrompt() async {
    final uid = AuthService.instance.uid;
    if (uid == null || !AuthService.instance.firebaseReady) return false;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_doneKey(uid)) == true) return false;
    return LocalStorage.hasLegacyData();
  }

  static Future<void> markDecided() async {
    final uid = AuthService.instance.uid;
    if (uid == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_doneKey(uid), true);
  }

  /// Menggabungkan data lama ke akun (tidak menimpa item yang ID-nya sudah ada), lalu
  /// menghapus data lama dari perangkat agar tidak terbaca akun lain.
  static Future<void> importToAccount() async {
    final legacyCourses = await LocalStorage.loadLegacyCourses();
    final legacyTasks = await LocalStorage.loadLegacyTasks();
    final legacyHolidays = await LocalStorage.loadLegacyCustomHolidays();

    final courses = await LocalStorage.loadCourses();
    final courseIds = courses.map((item) => item.id).toSet();
    await LocalStorage.saveCourses([...courses, ...legacyCourses.where((Course c) => !courseIds.contains(c.id))]);

    final tasks = await LocalStorage.loadTasks();
    final taskIds = tasks.map((item) => item.id).toSet();
    await LocalStorage.saveTasks([...tasks, ...legacyTasks.where((TaskItem t) => !taskIds.contains(t.id))]);

    final holidays = await LocalStorage.loadCustomHolidays();
    final holidayIds = holidays.map((item) => item.id).toSet();
    await LocalStorage.saveCustomHolidays([...holidays, ...legacyHolidays.where((HolidayEntry h) => !holidayIds.contains(h.id))]);

    await LocalStorage.clearLegacyData();
    await markDecided();
  }

  static Future<void> discardLegacy() async {
    await LocalStorage.clearLegacyData();
    await markDecided();
  }
}
