import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/user_profile.dart';
import 'auth_service.dart';
import 'user_data_store.dart';
import 'user_session.dart';

/// Profil mahasiswa di Firestore: users/{uid}. ID dokumen = UID, bukan email.
class ProfileService {
  ProfileService._();

  static DocumentReference<Map<String, dynamic>>? _doc() {
    final uid = AuthService.instance.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance.collection('users').doc(uid);
  }

  /// Membaca profil milik akun yang sedang login. Null bila belum ada dokumennya.
  static Future<UserProfile?> load() async {
    final doc = _doc();
    final uid = AuthService.instance.uid;
    if (doc == null || uid == null) return null;
    DocumentSnapshot<Map<String, dynamic>> snapshot;
    try {
      snapshot = await doc.get().timeout(const Duration(seconds: 8));
    } on TimeoutException {
      snapshot = await doc.get(const GetOptions(source: Source.cache));
    }
    final data = snapshot.data();
    if (!snapshot.exists || data == null) return null;
    return UserProfile.fromMap(uid, UserDataStore.plain(data));
  }

  /// Memuat profil; bila belum ada (mis. gagal dibuat saat registrasi), dibuat dari data akun.
  static Future<UserProfile> ensureProfile() async {
    final uid = AuthService.instance.uid;
    if (uid == null) throw StateError('Belum login.');
    final existing = await load();
    if (existing != null) {
      UserSession.instance.profile.value = existing;
      return existing;
    }
    final user = AuthService.instance.currentUser;
    final fallbackName = (user?.displayName ?? '').trim();
    final profile = UserProfile(
      uid: uid,
      displayName: fallbackName.isNotEmpty ? fallbackName : 'Mahasiswa',
      email: AuthService.instance.email,
    );
    await create(profile);
    return profile;
  }

  static Future<void> create(UserProfile profile) async {
    final doc = _doc();
    if (doc == null) return;
    final payload = {
      ...profile.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    UserSession.instance.profile.value = profile;
    await UserDataStore.settle(doc.set(payload));
  }

  /// Menyimpan perubahan profil. Tampilan langsung diperbarui; penyimpanan ke server
  /// akan tuntas otomatis saat perangkat online. Mengembalikan false bila belum terkonfirmasi server.
  static Future<bool> update(UserProfile profile) async {
    final doc = _doc();
    if (doc == null) return false;
    final payload = {...profile.toMap(), 'updatedAt': FieldValue.serverTimestamp()};
    UserSession.instance.profile.value = profile;
    try {
      return await UserDataStore.settle(doc.set(payload, SetOptions(merge: true)));
    } catch (error) {
      debugPrint('Gagal menyimpan profil: $error');
      rethrow;
    }
  }

  static Future<void> deleteProfileDocument() async {
    final doc = _doc();
    if (doc == null) return;
    await doc.delete();
  }
}
