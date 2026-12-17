import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/course.dart';
import '../models/holiday_entry.dart';
import '../models/task_item.dart';
import 'auth_service.dart';
import 'user_data_store.dart';

/// Pintu tunggal penyimpanan data aplikasi.
///
/// - Jika Firebase aktif: data pribadi (jadwal, tugas, hari libur pribadi) disimpan di
///   Firestore pada users/{uid}/..., terpisah per akun. Firestore menyimpan cache
///   di perangkat sehingga tetap dapat dipakai saat offline.
/// - Jika Firebase belum dikonfigurasi (mode lokal): perilaku lama dengan
///   SharedPreferences tetap dipakai, supaya aplikasi masih bisa dijalankan.
///
/// Tanda tangan method sengaja tidak berubah agar semua halaman lama tetap berfungsi.
class LocalStorage {
  static const _coursesKey = 'ruangkampus_courses_v1';
  static const _tasksKey = 'ruangkampus_tasks_v1';
  static const _customHolidaysKey = 'ruangkampus_custom_holidays_v1';
  static const _holidayCachePrefix = 'ruangkampus_holiday_api_';

  static bool get _cloud => AuthService.instance.firebaseReady;

  static List<T> _parseRows<T>(List<Map<String, dynamic>> rows, T Function(Map<String, dynamic>) parse) {
    final result = <T>[];
    for (final row in rows) {
      try {
        result.add(parse(row));
      } catch (error) {
        debugPrint('Data dilewati karena tidak dapat dibaca: $error');
      }
    }
    return result;
  }

  // ------------------------------------------------------------- Jadwal kuliah

  static Future<List<Course>> loadCourses() async {
    if (_cloud) {
      return _parseRows(await UserDataStore.loadAll(UserDataStore.courses), Course.fromJson);
    }
    return loadLegacyCourses();
  }

  static Future<void> saveCourses(List<Course> items) async {
    if (_cloud) {
      await UserDataStore.replaceAll(UserDataStore.courses, items.map((item) => item.toJson()).toList());
      return;
    }
    await saveLegacyCourses(items);
  }

  // -------------------------------------------------------------------- Tugas

  static Future<List<TaskItem>> loadTasks() async {
    if (_cloud) {
      return _parseRows(await UserDataStore.loadAll(UserDataStore.tasks), TaskItem.fromJson);
    }
    return loadLegacyTasks();
  }

  static Future<void> saveTasks(List<TaskItem> items) async {
    if (_cloud) {
      await UserDataStore.replaceAll(UserDataStore.tasks, items.map((item) => item.toJson()).toList());
      return;
    }
    await saveLegacyTasks(items);
  }

  // ------------------------------------------------- Hari libur kampus/pribadi

  static Future<List<HolidayEntry>> loadCustomHolidays() async {
    if (_cloud) {
      return _parseRows(await UserDataStore.loadAll(UserDataStore.customHolidays), HolidayEntry.fromJson);
    }
    return loadLegacyCustomHolidays();
  }

  static Future<void> saveCustomHolidays(List<HolidayEntry> items) async {
    if (_cloud) {
      await UserDataStore.replaceAll(UserDataStore.customHolidays, items.map((item) => item.toJson()).toList());
      return;
    }
    await saveLegacyCustomHolidays(items);
  }

  // ------------------------------------------ Cache API hari libur (data umum)

  static Future<List<Map<String, dynamic>>?> loadHolidayApiCache(int year) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_holidayCachePrefix$year');
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static Future<void> saveHolidayApiCache(int year, List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_holidayCachePrefix$year', jsonEncode(items));
  }

  // ------------------------------------------ Penyimpanan lama (SharedPreferences)
  // Dipertahankan untuk mode lokal dan untuk mengimpor data lama ke akun.

  static Future<List<Course>> loadLegacyCourses() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_coursesKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((item) => Course.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveLegacyCourses(List<Course> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _coursesKey,
      jsonEncode(items.map((item) => item.toJson()).toList()),
    );
  }

  static Future<List<TaskItem>> loadLegacyTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_tasksKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((item) => TaskItem.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveLegacyTasks(List<TaskItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _tasksKey,
      jsonEncode(items.map((item) => item.toJson()).toList()),
    );
  }

  static Future<List<HolidayEntry>> loadLegacyCustomHolidays() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_customHolidaysKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((item) => HolidayEntry.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveLegacyCustomHolidays(List<HolidayEntry> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _customHolidaysKey,
      jsonEncode(items.map((item) => item.toJson()).toList()),
    );
  }

  /// True bila masih ada data lama di perangkat (dari sebelum fitur akun).
  static Future<bool> hasLegacyData() async {
    final courses = await loadLegacyCourses();
    if (courses.isNotEmpty) return true;
    final tasks = await loadLegacyTasks();
    if (tasks.isNotEmpty) return true;
    final holidays = await loadLegacyCustomHolidays();
    return holidays.isNotEmpty;
  }

  static Future<void> clearLegacyData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_coursesKey);
    await prefs.remove(_tasksKey);
    await prefs.remove(_customHolidaysKey);
  }
}
