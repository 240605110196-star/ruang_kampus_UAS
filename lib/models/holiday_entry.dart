enum HolidayKind { national, campus, personal }

class HolidayEntry {
  final String id;
  final DateTime date;
  final String name;
  final String description;
  final HolidayKind kind;
  final bool editable;

  const HolidayEntry({
    required this.id,
    required this.date,
    required this.name,
    this.description = '',
    required this.kind,
    required this.editable,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': _dateKey(date),
        'name': name,
        'description': description,
        'kind': kind.name,
        'editable': editable,
      };

  factory HolidayEntry.fromJson(Map<String, dynamic> json) {
    final kindName = (json['kind'] ?? 'personal').toString();
    return HolidayEntry(
      id: (json['id'] ?? '').toString(),
      date: DateTime.tryParse((json['date'] ?? '').toString()) ?? DateTime.now(),
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      kind: HolidayKind.values.firstWhere(
        (item) => item.name == kindName,
        orElse: () => HolidayKind.personal,
      ),
      editable: json['editable'] == true,
    );
  }
}

String _dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
