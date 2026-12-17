enum EventCategory {
  seminar,
  workshop,
  beasiswa,
  lomba,
  pelatihan,
  webinar,
  konferensi,
  programMahasiswa,
  pertukaranMahasiswa,
  organisasi,
  lainnya;

  String get label => switch (this) {
        EventCategory.seminar => 'Seminar',
        EventCategory.workshop => 'Workshop',
        EventCategory.beasiswa => 'Beasiswa',
        EventCategory.lomba => 'Lomba',
        EventCategory.pelatihan => 'Pelatihan',
        EventCategory.webinar => 'Webinar',
        EventCategory.konferensi => 'Konferensi',
        EventCategory.programMahasiswa => 'Program mahasiswa',
        EventCategory.pertukaranMahasiswa => 'Pertukaran mahasiswa',
        EventCategory.organisasi => 'Organisasi & kegiatan kampus',
        EventCategory.lainnya => 'Lainnya',
      };

  static EventCategory fromName(String? name) => EventCategory.values.firstWhere(
        (item) => item.name == name,
        orElse: () => EventCategory.lainnya,
      );
}

enum EventMode {
  offline,
  online,
  hybrid;

  String get label => switch (this) {
        EventMode.offline => 'Offline',
        EventMode.online => 'Online',
        EventMode.hybrid => 'Hybrid',
      };

  static EventMode? tryFromName(String? name) {
    for (final item in EventMode.values) {
      if (item.name == name) return item;
    }
    return null;
  }
}

enum EventSource {
  poster,
  whatsapp,
  manual;

  String get label => switch (this) {
        EventSource.poster => 'Poster (OCR)',
        EventSource.whatsapp => 'Teks WhatsApp',
        EventSource.manual => 'Input manual',
      };

  static EventSource fromName(String? name) => EventSource.values.firstWhere(
        (item) => item.name == name,
        orElse: () => EventSource.manual,
      );
}

/// Pilihan pengingat sebelum event dimulai (menit). 0 = tanpa pengingat.
const List<int> kEventReminderOptions = [0, 60, 180, 1440];

String eventReminderLabel(int minutes) => switch (minutes) {
      0 => 'Tanpa pengingat',
      60 => '1 jam sebelumnya',
      180 => '3 jam sebelumnya',
      1440 => '1 hari sebelumnya',
      _ => '$minutes menit sebelumnya',
    };

/// Event/agenda pribadi milik satu akun (users/{uid}/agendas/{id}).
class EventItem {
  final String id;
  final String ownerUid;
  final String title;
  final EventCategory category;
  final DateTime date; // hanya tanggal
  final String startTime; // 'HH:mm' atau kosong
  final String endTime; // 'HH:mm' atau kosong
  final EventMode mode;
  final String location;
  final String onlinePlatform;
  final String registrationLink;
  final String meetingLink;
  final String organizer;
  final String description;
  final EventSource source;
  final DateTime? registrationDeadline;
  final int remindBeforeMinutes;
  final bool remindRegistrationDeadline;
  final bool isDone;
  final bool isFavorite;
  final DateTime createdAt;
  final DateTime updatedAt;

  const EventItem({
    required this.id,
    this.ownerUid = '',
    required this.title,
    required this.category,
    required this.date,
    this.startTime = '',
    this.endTime = '',
    required this.mode,
    this.location = '',
    this.onlinePlatform = '',
    this.registrationLink = '',
    this.meetingLink = '',
    this.organizer = '',
    this.description = '',
    this.source = EventSource.manual,
    this.registrationDeadline,
    this.remindBeforeMinutes = 1440,
    this.remindRegistrationDeadline = true,
    this.isDone = false,
    this.isFavorite = false,
    required this.createdAt,
    required this.updatedAt,
  });

  DateTime get dateOnly => DateTime(date.year, date.month, date.day);

  /// Waktu mulai lengkap bila jam diketahui, atau null.
  DateTime? get startDateTime {
    final parts = parseHm(startTime);
    if (parts == null) return null;
    return DateTime(date.year, date.month, date.day, parts.$1, parts.$2);
  }

  EventItem copyWith({
    String? ownerUid,
    String? title,
    EventCategory? category,
    DateTime? date,
    String? startTime,
    String? endTime,
    EventMode? mode,
    String? location,
    String? onlinePlatform,
    String? registrationLink,
    String? meetingLink,
    String? organizer,
    String? description,
    EventSource? source,
    Object? registrationDeadline = _keep,
    int? remindBeforeMinutes,
    bool? remindRegistrationDeadline,
    bool? isDone,
    bool? isFavorite,
    DateTime? updatedAt,
  }) =>
      EventItem(
        id: id,
        ownerUid: ownerUid ?? this.ownerUid,
        title: title ?? this.title,
        category: category ?? this.category,
        date: date ?? this.date,
        startTime: startTime ?? this.startTime,
        endTime: endTime ?? this.endTime,
        mode: mode ?? this.mode,
        location: location ?? this.location,
        onlinePlatform: onlinePlatform ?? this.onlinePlatform,
        registrationLink: registrationLink ?? this.registrationLink,
        meetingLink: meetingLink ?? this.meetingLink,
        organizer: organizer ?? this.organizer,
        description: description ?? this.description,
        source: source ?? this.source,
        registrationDeadline:
            identical(registrationDeadline, _keep) ? this.registrationDeadline : registrationDeadline as DateTime?,
        remindBeforeMinutes: remindBeforeMinutes ?? this.remindBeforeMinutes,
        remindRegistrationDeadline: remindRegistrationDeadline ?? this.remindRegistrationDeadline,
        isDone: isDone ?? this.isDone,
        isFavorite: isFavorite ?? this.isFavorite,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'ownerUid': ownerUid,
        'title': title,
        'category': category.name,
        'date': dateKey(date),
        'startTime': startTime,
        'endTime': endTime,
        'mode': mode.name,
        'location': location,
        'onlinePlatform': onlinePlatform,
        'registrationLink': registrationLink,
        'meetingLink': meetingLink,
        'organizer': organizer,
        'description': description,
        'source': source.name,
        'registrationDeadline': registrationDeadline == null ? null : dateKey(registrationDeadline!),
        'remindBeforeMinutes': remindBeforeMinutes,
        'remindRegistrationDeadline': remindRegistrationDeadline,
        'isDone': isDone,
        'isFavorite': isFavorite,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory EventItem.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    final date = DateTime.tryParse((json['date'] ?? '').toString()) ?? now;
    final deadline = DateTime.tryParse((json['registrationDeadline'] ?? '').toString());
    return EventItem(
      id: (json['id'] ?? '').toString(),
      ownerUid: (json['ownerUid'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      category: EventCategory.fromName(json['category']?.toString()),
      date: DateTime(date.year, date.month, date.day),
      startTime: (json['startTime'] ?? '').toString(),
      endTime: (json['endTime'] ?? '').toString(),
      mode: EventMode.tryFromName(json['mode']?.toString()) ?? EventMode.offline,
      location: (json['location'] ?? '').toString(),
      onlinePlatform: (json['onlinePlatform'] ?? '').toString(),
      registrationLink: (json['registrationLink'] ?? '').toString(),
      meetingLink: (json['meetingLink'] ?? '').toString(),
      organizer: (json['organizer'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      source: EventSource.fromName(json['source']?.toString()),
      registrationDeadline: deadline == null ? null : DateTime(deadline.year, deadline.month, deadline.day),
      remindBeforeMinutes: json['remindBeforeMinutes'] is num ? (json['remindBeforeMinutes'] as num).toInt() : 1440,
      remindRegistrationDeadline: json['remindRegistrationDeadline'] != false,
      isDone: json['isDone'] == true,
      isFavorite: json['isFavorite'] == true,
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ?? now,
      updatedAt: DateTime.tryParse((json['updatedAt'] ?? '').toString()) ?? now,
    );
  }
}

const Object _keep = Object();

String dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

/// Mengurai 'HH:mm' / 'HH.mm' menjadi (jam, menit), atau null bila tidak valid.
(int, int)? parseHm(String value) {
  final match = RegExp(r'^(\d{1,2})[:.](\d{2})$').firstMatch(value.trim());
  if (match == null) return null;
  final hour = int.parse(match.group(1)!);
  final minute = int.parse(match.group(2)!);
  if (hour > 23 || minute > 59) return null;
  return (hour, minute);
}

String formatHm(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
