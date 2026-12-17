import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/course.dart';
import '../models/event_item.dart';
import '../models/task_item.dart';
import 'event_store.dart';
import 'local_storage.dart';
import 'user_session.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings);

    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestNotificationsPermission();
    _initialized = true;
  }

  /// Membatalkan semua pengingat (dipakai saat logout/hapus akun agar tidak bocor ke akun lain).
  Future<void> cancelAll() async {
    if (!_initialized || kIsWeb) return;
    await _plugin.cancelAll();
  }

  Future<void> rescheduleAll() async {
    if (!_initialized || kIsWeb) return;
    final prefs = UserSession.instance.notificationPrefs;
    final courses = await LocalStorage.loadCourses();
    final tasks = await LocalStorage.loadTasks();
    final events = await EventStore.loadEvents();
    await _plugin.cancelAll();
    if (prefs.classReminders) {
      for (final course in courses) {
        await scheduleCourseReminder(course);
      }
    }
    if (prefs.taskReminders) {
      for (final task in tasks) {
        await scheduleTaskReminders(task);
      }
    }
    if (prefs.eventReminders) {
      for (final event in events) {
        await scheduleEventReminders(event);
      }
    }
  }

  Future<void> scheduleCourseReminder(Course course) async {
    if (!_initialized || kIsWeb) return;
    if (!UserSession.instance.notificationPrefs.classReminders) return;
    final parts = _timeParts(course.startTime);
    if (parts == null) return;

    final now = tz.TZDateTime.now(tz.local);
    var target = _nextWeekdayTime(course.weekday, parts.$1, parts.$2).subtract(const Duration(minutes: 30));
    if (!target.isAfter(now)) target = target.add(const Duration(days: 7));

    final id = _stableId('course-${course.id}');
    await _plugin.cancel(id);
    await _plugin.zonedSchedule(
      id,
      'Pengingat kelas: ${course.name}',
      'Kelas dimulai 30 menit lagi. ${course.room.isEmpty ? '' : 'Ruang: ${course.room}'}',
      target,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'ruangkampus_kelas',
          'Pengingat kelas',
          channelDescription: 'Pengingat jadwal perkuliahan setiap minggu.',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );
  }

  Future<void> cancelCourseReminder(Course course) async {
    if (!_initialized || kIsWeb) return;
    await _plugin.cancel(_stableId('course-${course.id}'));
  }

  Future<void> scheduleTaskReminders(TaskItem task) async {
    if (!_initialized || kIsWeb) return;
    await cancelTaskReminders(task);
    if (!UserSession.instance.notificationPrefs.taskReminders) return;
    if (task.status == 'submitted' || task.status == 'graded') return;

    final deadline = tz.TZDateTime.from(task.deadline, tz.local);
    final now = tz.TZDateTime.now(tz.local);
    if (task.remindOneDay) {
      final reminder = deadline.subtract(const Duration(days: 1));
      if (reminder.isAfter(now)) {
        await _scheduleTask(task, 'one-day', reminder, 'Deadline besok: ${task.title}', 'Tugas ${task.courseName} akan jatuh tempo besok.');
      }
    }
    if (task.remindTwoHours) {
      final reminder = deadline.subtract(const Duration(hours: 2));
      if (reminder.isAfter(now)) {
        await _scheduleTask(task, 'two-hours', reminder, 'Deadline 2 jam lagi: ${task.title}', 'Periksa dan kumpulkan tugas ${task.courseName}.');
      }
    }
  }

  Future<void> _scheduleTask(TaskItem task, String suffix, tz.TZDateTime when, String title, String body) async {
    await _plugin.zonedSchedule(
      _stableId('task-${task.id}-$suffix'),
      title,
      body,
      when,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'ruangkampus_tugas',
          'Pengingat tugas',
          channelDescription: 'Pengingat tenggat tugas kuliah.',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<void> cancelTaskReminders(TaskItem task) async {
    if (!_initialized || kIsWeb) return;
    await _plugin.cancel(_stableId('task-${task.id}-one-day'));
    await _plugin.cancel(_stableId('task-${task.id}-two-hours'));
  }

  // ------------------------------------------------------------------ Event

  /// Menjadwalkan pengingat event: sebelum event dimulai dan (bila ada) sebelum deadline pendaftaran.
  /// ID notifikasi bersifat tetap per event, jadi memanggil ini berulang tidak membuat notifikasi ganda.
  Future<void> scheduleEventReminders(EventItem event) async {
    if (!_initialized || kIsWeb) return;
    await cancelEventReminders(event);
    if (event.isDone) return;
    if (!UserSession.instance.notificationPrefs.eventReminders) return;

    final now = tz.TZDateTime.now(tz.local);

    if (event.remindBeforeMinutes > 0) {
      final hm = parseHm(event.startTime);
      final start = tz.TZDateTime(
        tz.local,
        event.date.year,
        event.date.month,
        event.date.day,
        hm?.$1 ?? 8, // jam belum diketahui: pengingat mengacu ke pukul 08.00 hari acara
        hm?.$2 ?? 0,
      );
      final reminder = start.subtract(Duration(minutes: event.remindBeforeMinutes));
      if (reminder.isAfter(now)) {
        await _scheduleEvent(
          event,
          'start',
          reminder,
          'Pengingat event: ${event.title}',
          hm == null ? 'Event berlangsung pada ${_dateLabel(event.date)}.' : 'Event dimulai pukul ${event.startTime} WIB.',
        );
      }
    }

    final deadline = event.registrationDeadline;
    if (deadline != null && event.remindRegistrationDeadline) {
      final deadlineMorning = tz.TZDateTime(tz.local, deadline.year, deadline.month, deadline.day, 8, 0);
      var reminder = deadlineMorning.subtract(const Duration(days: 1));
      if (!reminder.isAfter(now)) reminder = deadlineMorning;
      if (reminder.isAfter(now)) {
        await _scheduleEvent(
          event,
          'registration',
          reminder,
          'Deadline pendaftaran: ${event.title}',
          'Batas pendaftaran ${_dateLabel(deadline)}.',
        );
      }
    }
  }

  Future<void> cancelEventReminders(EventItem event) async {
    if (!_initialized || kIsWeb) return;
    await _plugin.cancel(_stableId('event-${event.id}-start'));
    await _plugin.cancel(_stableId('event-${event.id}-registration'));
  }

  Future<void> _scheduleEvent(EventItem event, String suffix, tz.TZDateTime when, String title, String body) async {
    await _plugin.zonedSchedule(
      _stableId('event-${event.id}-$suffix'),
      title,
      body,
      when,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'ruangkampus_event',
          'Pengingat event',
          channelDescription: 'Pengingat event kampus dan deadline pendaftaran.',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  String _dateLabel(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  tz.TZDateTime _nextWeekdayTime(int weekday, int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var daysAhead = (weekday - now.weekday) % 7;
    var candidate = tz.TZDateTime(tz.local, now.year, now.month, now.day + daysAhead, hour, minute);
    if (!candidate.isAfter(now)) {
      candidate = candidate.add(const Duration(days: 7));
    }
    return candidate;
  }

  (int, int)? _timeParts(String value) {
    final match = RegExp(r'^(\d{1,2})[:.](\d{2})$').firstMatch(value.trim());
    if (match == null) return null;
    final hour = int.tryParse(match.group(1)!);
    final minute = int.tryParse(match.group(2)!);
    if (hour == null || minute == null || hour > 23 || minute > 59) return null;
    return (hour, minute);
  }

  int _stableId(String value) {
    var hash = 0x811c9dc5;
    for (final code in value.codeUnits) {
      hash ^= code;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }
}
