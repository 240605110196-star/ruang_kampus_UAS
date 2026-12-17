class Course {
  final String id;
  final String code;
  final String name;
  final int credits;
  final String lecturer;
  final int weekday; // DateTime weekday: Monday=1 .. Sunday=7
  final String startTime;
  final String endTime;
  final String section;
  final String room;
  final String semester;
  final String academicYear;

  const Course({
    required this.id,
    required this.code,
    required this.name,
    required this.credits,
    required this.lecturer,
    required this.weekday,
    required this.startTime,
    required this.endTime,
    required this.section,
    required this.room,
    required this.semester,
    required this.academicYear,
  });

  Course copyWith({
    String? id,
    String? code,
    String? name,
    int? credits,
    String? lecturer,
    int? weekday,
    String? startTime,
    String? endTime,
    String? section,
    String? room,
    String? semester,
    String? academicYear,
  }) {
    return Course(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      credits: credits ?? this.credits,
      lecturer: lecturer ?? this.lecturer,
      weekday: weekday ?? this.weekday,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      section: section ?? this.section,
      room: room ?? this.room,
      semester: semester ?? this.semester,
      academicYear: academicYear ?? this.academicYear,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'name': name,
        'credits': credits,
        'lecturer': lecturer,
        'weekday': weekday,
        'startTime': startTime,
        'endTime': endTime,
        'section': section,
        'room': room,
        'semester': semester,
        'academicYear': academicYear,
      };

  factory Course.fromJson(Map<String, dynamic> json) => Course(
        id: (json['id'] ?? DateTime.now().microsecondsSinceEpoch).toString(),
        code: (json['code'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        credits: int.tryParse('${json['credits'] ?? 0}') ?? 0,
        lecturer: (json['lecturer'] ?? '').toString(),
        weekday: int.tryParse('${json['weekday'] ?? 1}') ?? 1,
        startTime: (json['startTime'] ?? '08:00').toString(),
        endTime: (json['endTime'] ?? '10:00').toString(),
        section: (json['section'] ?? '').toString(),
        room: (json['room'] ?? '').toString(),
        semester: (json['semester'] ?? '').toString(),
        academicYear: (json['academicYear'] ?? '').toString(),
      );

  static const weekdayNames = <int, String>{
    1: 'Senin',
    2: 'Selasa',
    3: 'Rabu',
    4: 'Kamis',
    5: 'Jumat',
    6: 'Sabtu',
    7: 'Minggu',
  };

  String get weekdayName => weekdayNames[weekday] ?? 'Senin';
}
