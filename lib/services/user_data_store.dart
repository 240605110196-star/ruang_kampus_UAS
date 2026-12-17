import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'auth_service.dart';

/// Akses Firestore untuk data pribadi: SELALU di bawah users/{uid}/...
/// UID diambil dari akun yang sedang login, bukan dari parameter pemanggil,
/// sehingga satu akun tidak dapat membaca atau mengubah data akun lain.
class UserDataStore {
  UserDataStore._();

  static const String courses = 'courses';
  static const String tasks = 'tasks';
  static const String agendas = 'agendas';
  static const String savedEvents = 'saved_events';
  static const String customHolidays = 'custom_holidays';

  /// Semua subkoleksi pribadi (dipakai saat menghapus akun).
  static const List<String> allCollections = [courses, tasks, agendas, savedEvents, customHolidays];

  static const Duration _readTimeout = Duration(seconds: 8);
  static const Duration _writeTimeout = Duration(seconds: 8);

  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>>? _col(String name) {
    final uid = AuthService.instance.uid;
    if (uid == null) return null;
    return _db.collection('users').doc(uid).collection(name);
  }

  static String safeId(String id) {
    final cleaned = id.replaceAll('/', '_').trim();
    return cleaned.isEmpty ? DateTime.now().microsecondsSinceEpoch.toString() : cleaned;
  }

  /// Mengubah tipe khusus Firestore (Timestamp) menjadi tipe Dart biasa.
  static Map<String, dynamic> plain(Map<String, dynamic> data) {
    return data.map((key, value) {
      if (value is Timestamp) return MapEntry(key, value.toDate());
      if (value is Map<String, dynamic>) return MapEntry(key, plain(value));
      return MapEntry(key, value);
    });
  }

  static Future<QuerySnapshot<Map<String, dynamic>>?> _read(CollectionReference<Map<String, dynamic>> col) async {
    try {
      return await col.get().timeout(_readTimeout);
    } catch (_) {
      try {
        return await col.get(const GetOptions(source: Source.cache));
      } catch (error) {
        debugPrint('Gagal membaca ${col.path}: $error');
        return null;
      }
    }
  }

  static Future<List<Map<String, dynamic>>> loadAll(String name) async {
    final col = _col(name);
    if (col == null) return [];
    final snapshot = await _read(col);
    if (snapshot == null) return [];
    return snapshot.docs.map((doc) {
      final data = plain(doc.data());
      data.putIfAbsent('id', () => doc.id);
      return data;
    }).toList();
  }

  /// Menunggu penulisan selesai, tetapi tidak menggantung bila perangkat offline:
  /// Firestore menyimpan penulisan di antrean dan mengirimnya saat online.
  /// Mengembalikan false bila belum terkonfirmasi server (tersimpan di perangkat).
  static Future<bool> settle(Future<void> write) async {
    try {
      await write.timeout(_writeTimeout);
      return true;
    } on TimeoutException {
      return false;
    }
  }

  static Future<bool> upsert(String name, String id, Map<String, dynamic> data) async {
    final col = _col(name);
    if (col == null) return false;
    final payload = {...data, 'updatedAt': FieldValue.serverTimestamp()};
    return settle(col.doc(safeId(id)).set(payload));
  }

  static Future<bool> remove(String name, String id) async {
    final col = _col(name);
    if (col == null) return false;
    return settle(col.doc(safeId(id)).delete());
  }

  /// Menyamakan isi koleksi dengan [items] (tambah/ubah yang ada, hapus yang tidak ada).
  static Future<void> replaceAll(String name, List<Map<String, dynamic>> items) async {
    final col = _col(name);
    if (col == null) return;
    final snapshot = await _read(col);
    final keep = items.map((item) => safeId((item['id'] ?? '').toString())).toSet();
    final existing = snapshot?.docs.map((doc) => doc.id).toList() ?? <String>[];

    final operations = <void Function(WriteBatch batch)>[];
    for (final item in items) {
      final ref = col.doc(safeId((item['id'] ?? '').toString()));
      final payload = {...item, 'updatedAt': FieldValue.serverTimestamp()};
      operations.add((batch) => batch.set(ref, payload));
    }
    for (final id in existing) {
      if (!keep.contains(id)) {
        final ref = col.doc(id);
        operations.add((batch) => batch.delete(ref));
      }
    }

    const chunkSize = 400;
    for (var start = 0; start < operations.length; start += chunkSize) {
      final batch = _db.batch();
      final end = start + chunkSize > operations.length ? operations.length : start + chunkSize;
      for (var i = start; i < end; i++) {
        operations[i](batch);
      }
      await settle(batch.commit());
    }
  }

  /// Menghapus seluruh dokumen pada semua subkoleksi pribadi akun yang sedang login.
  static Future<void> deleteAllPersonalData() async {
    for (final name in allCollections) {
      final col = _col(name);
      if (col == null) continue;
      final snapshot = await _read(col);
      if (snapshot == null) continue;
      const chunkSize = 400;
      final docs = snapshot.docs;
      for (var start = 0; start < docs.length; start += chunkSize) {
        final batch = _db.batch();
        final end = start + chunkSize > docs.length ? docs.length : start + chunkSize;
        for (var i = start; i < end; i++) {
          batch.delete(docs[i].reference);
        }
        await batch.commit();
      }
    }
  }
}
