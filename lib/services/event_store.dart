import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/event_item.dart';
import 'auth_service.dart';
import 'user_data_store.dart';

/// Penyimpanan event/agenda pribadi: users/{uid}/agendas/{id}.
/// Pada mode lokal (Firebase belum dikonfigurasi) disimpan di SharedPreferences.
class EventStore {
  EventStore._();

  static const _localKey = 'ruangkampus_events_v1';

  static bool get _cloud => AuthService.instance.firebaseReady;

  static Future<List<EventItem>> loadEvents() async {
    final rows = _cloud ? await UserDataStore.loadAll(UserDataStore.agendas) : await _loadLocalRows();
    final events = <EventItem>[];
    for (final row in rows) {
      try {
        final event = EventItem.fromJson(row);
        if (event.id.isNotEmpty) events.add(event);
      } catch (error) {
        debugPrint('Event dilewati karena tidak dapat dibaca: $error');
      }
    }
    events.sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      return byDate != 0 ? byDate : a.startTime.compareTo(b.startTime);
    });
    return events;
  }

  /// Menyimpan (tambah/ubah) satu event. Mengembalikan false bila baru tersimpan di perangkat
  /// dan belum terkonfirmasi server (akan tersinkron otomatis saat online).
  static Future<bool> saveEvent(EventItem event) async {
    if (_cloud) {
      final owned = event.copyWith(ownerUid: AuthService.instance.uid ?? '', updatedAt: DateTime.now());
      return UserDataStore.upsert(UserDataStore.agendas, owned.id, owned.toJson());
    }
    final rows = await _loadLocalRows();
    final next = event.copyWith(updatedAt: DateTime.now()).toJson();
    final index = rows.indexWhere((row) => row['id'] == event.id);
    if (index >= 0) {
      rows[index] = next;
    } else {
      rows.add(next);
    }
    await _saveLocalRows(rows);
    return true;
  }

  static Future<void> deleteEvent(String id) async {
    if (_cloud) {
      await UserDataStore.remove(UserDataStore.agendas, id);
      return;
    }
    final rows = await _loadLocalRows();
    rows.removeWhere((row) => row['id'] == id);
    await _saveLocalRows(rows);
  }

  static String newId() => 'event-${DateTime.now().microsecondsSinceEpoch}';

  static Future<List<Map<String, dynamic>>> _loadLocalRows() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_localKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<void> _saveLocalRows(List<Map<String, dynamic>> rows) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_localKey, jsonEncode(rows));
  }
}
