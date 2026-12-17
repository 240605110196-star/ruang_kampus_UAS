/// Preferensi notifikasi per akun (disimpan di dokumen profil).
class NotificationPreferences {
  final bool classReminders;
  final bool taskReminders;
  final bool eventReminders;

  const NotificationPreferences({
    this.classReminders = true,
    this.taskReminders = true,
    this.eventReminders = true,
  });

  NotificationPreferences copyWith({bool? classReminders, bool? taskReminders, bool? eventReminders}) =>
      NotificationPreferences(
        classReminders: classReminders ?? this.classReminders,
        taskReminders: taskReminders ?? this.taskReminders,
        eventReminders: eventReminders ?? this.eventReminders,
      );

  Map<String, dynamic> toMap() => {
        'classReminders': classReminders,
        'taskReminders': taskReminders,
        'eventReminders': eventReminders,
      };

  factory NotificationPreferences.fromMap(dynamic value) {
    if (value is! Map) return const NotificationPreferences();
    return NotificationPreferences(
      classReminders: value['classReminders'] != false,
      taskReminders: value['taskReminders'] != false,
      eventReminders: value['eventReminders'] != false,
    );
  }
}

/// Profil mahasiswa. ID dokumen = UID Firebase Authentication, bukan email.
/// Password TIDAK PERNAH disimpan di sini.
class UserProfile {
  final String uid;
  final String displayName;
  final String email;
  final String faculty;
  final String studyProgram;
  final int? semester;
  final int? entryYear;
  final List<String> interests;

  /// Disediakan sesuai struktur data; foto kecil disimpan di [photoData].
  final String photoUrl;

  /// Foto profil yang sudah dikecilkan, disimpan sebagai base64 (tanpa Firebase Storage).
  final String photoData;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final NotificationPreferences notificationPreferences;

  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.email,
    this.faculty = '',
    this.studyProgram = '',
    this.semester,
    this.entryYear,
    this.interests = const [],
    this.photoUrl = '',
    this.photoData = '',
    this.createdAt,
    this.updatedAt,
    this.notificationPreferences = const NotificationPreferences(),
  });

  bool get hasAcademicInfo =>
      faculty.isNotEmpty || studyProgram.isNotEmpty || semester != null || entryYear != null;

  bool get isEmptyOptional => !hasAcademicInfo && interests.isEmpty;

  UserProfile copyWith({
    String? displayName,
    String? faculty,
    String? studyProgram,
    Object? semester = _keep,
    Object? entryYear = _keep,
    List<String>? interests,
    String? photoUrl,
    String? photoData,
    NotificationPreferences? notificationPreferences,
  }) =>
      UserProfile(
        uid: uid,
        displayName: displayName ?? this.displayName,
        email: email,
        faculty: faculty ?? this.faculty,
        studyProgram: studyProgram ?? this.studyProgram,
        semester: identical(semester, _keep) ? this.semester : semester as int?,
        entryYear: identical(entryYear, _keep) ? this.entryYear : entryYear as int?,
        interests: interests ?? this.interests,
        photoUrl: photoUrl ?? this.photoUrl,
        photoData: photoData ?? this.photoData,
        createdAt: createdAt,
        updatedAt: updatedAt,
        notificationPreferences: notificationPreferences ?? this.notificationPreferences,
      );

  /// Peta data untuk Firestore (tanpa timestamp; ditambahkan oleh layanan).
  Map<String, dynamic> toMap() => {
        'displayName': displayName,
        'email': email,
        'faculty': faculty,
        'studyProgram': studyProgram,
        'semester': semester,
        'entryYear': entryYear,
        'interests': interests,
        'photoUrl': photoUrl,
        'photoData': photoData,
        'notificationPreferences': notificationPreferences.toMap(),
      };

  factory UserProfile.fromMap(String uid, Map<String, dynamic> map) => UserProfile(
        uid: uid,
        displayName: (map['displayName'] ?? '').toString(),
        email: (map['email'] ?? '').toString(),
        faculty: (map['faculty'] ?? '').toString(),
        studyProgram: (map['studyProgram'] ?? '').toString(),
        semester: _asInt(map['semester']),
        entryYear: _asInt(map['entryYear']),
        interests: map['interests'] is List
            ? (map['interests'] as List).map((item) => item.toString()).toList()
            : const [],
        photoUrl: (map['photoUrl'] ?? '').toString(),
        photoData: (map['photoData'] ?? '').toString(),
        createdAt: _asDate(map['createdAt']),
        updatedAt: _asDate(map['updatedAt']),
        notificationPreferences: NotificationPreferences.fromMap(map['notificationPreferences']),
      );
}

const Object _keep = Object();

int? _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse((value ?? '').toString());
}

DateTime? _asDate(dynamic value) {
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}
