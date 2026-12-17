class TaskItem {
  final String id;
  final String title;
  final String courseId;
  final String courseName;
  final String description;
  final DateTime deadline;
  final String status; // todo, doing, submitted, graded
  final bool remindOneDay;
  final bool remindTwoHours;

  const TaskItem({
    required this.id,
    required this.title,
    required this.courseId,
    required this.courseName,
    required this.description,
    required this.deadline,
    required this.status,
    required this.remindOneDay,
    required this.remindTwoHours,
  });

  TaskItem copyWith({
    String? id,
    String? title,
    String? courseId,
    String? courseName,
    String? description,
    DateTime? deadline,
    String? status,
    bool? remindOneDay,
    bool? remindTwoHours,
  }) =>
      TaskItem(
        id: id ?? this.id,
        title: title ?? this.title,
        courseId: courseId ?? this.courseId,
        courseName: courseName ?? this.courseName,
        description: description ?? this.description,
        deadline: deadline ?? this.deadline,
        status: status ?? this.status,
        remindOneDay: remindOneDay ?? this.remindOneDay,
        remindTwoHours: remindTwoHours ?? this.remindTwoHours,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'courseId': courseId,
        'courseName': courseName,
        'description': description,
        'deadline': deadline.toIso8601String(),
        'status': status,
        'remindOneDay': remindOneDay,
        'remindTwoHours': remindTwoHours,
      };

  factory TaskItem.fromJson(Map<String, dynamic> json) => TaskItem(
        id: (json['id'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        courseId: (json['courseId'] ?? '').toString(),
        courseName: (json['courseName'] ?? '').toString(),
        description: (json['description'] ?? '').toString(),
        deadline: DateTime.tryParse((json['deadline'] ?? '').toString()) ?? DateTime.now(),
        status: (json['status'] ?? 'todo').toString(),
        remindOneDay: json['remindOneDay'] != false,
        remindTwoHours: json['remindTwoHours'] != false,
      );
}
