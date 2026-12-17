import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../config/app_config.dart';
import '../models/event_item.dart';
import '../models/holiday_entry.dart';
import '../models/task_item.dart';
import '../services/event_store.dart';
import '../services/holiday_api_service.dart';
import '../services/local_storage.dart';
import 'events/event_detail_page.dart';

const Color _nationalColor = Color(0xFFD94D5C);
const Color _campusColor = Color(0xFF2E8B67);
const Color _personalColor = Color(0xFF8664C8);
const Color _eventColor = Color(0xFF1C9AA8);
const Color _taskColor = Color(0xFF315CCB);

Color _holidayColor(HolidayKind kind) => switch (kind) {
      HolidayKind.national => _nationalColor,
      HolidayKind.campus => _campusColor,
      HolidayKind.personal => _personalColor,
    };

enum _YearState { loading, ready, fromCache, offlineCache, unavailable, failed }

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  final HolidayApiService _api = HolidayApiService();
  final DateTime _today = DateUtils.dateOnly(DateTime.now());
  late DateTime _focusedDay;
  late DateTime _selectedDay;
  final Map<int, List<HolidayEntry>> _nationalByYear = {};
  final Set<int> _loadedYears = {};
  final Set<int> _loadingYears = {};
  List<HolidayEntry> _customHolidays = [];
  List<TaskItem> _tasks = [];
  List<EventItem> _agendaEvents = [];
  final Map<int, _YearState> _yearStates = {};

  bool get _loadingYear => _loadingYears.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _focusedDay = _today;
    _selectedDay = _today;
    _loadLocalData();
    _loadYear(_today.year);
  }

  Future<void> _loadLocalData() async {
    final holidays = await LocalStorage.loadCustomHolidays();
    final tasks = await LocalStorage.loadTasks();
    final events = await EventStore.loadEvents();
    if (!mounted) return;
    setState(() {
      _customHolidays = holidays;
      _tasks = tasks;
      _agendaEvents = events;
    });
  }

  /// Memuat hari libur nasional satu tahun. Hanya dipanggil untuk tahun yang sedang dilihat;
  /// hasilnya di-cache per tahun sehingga berpindah bulan dalam tahun yang sama tidak memanggil API lagi.
  Future<void> _loadYear(int year, {bool forceRefresh = false}) async {
    if (_loadingYears.contains(year)) return;
    if (_loadedYears.contains(year) && !forceRefresh) return;
    // Tahun yang sudah gagal/tidak tersedia tidak dicoba otomatis lagi; pengguna memakai "Coba lagi".
    final previous = _yearStates[year];
    if (!forceRefresh && (previous == _YearState.failed || previous == _YearState.unavailable)) return;
    _loadingYears.add(year);
    setState(() => _yearStates[year] = _YearState.loading);
    try {
      final result = await _api.loadYear(year, forceRefresh: forceRefresh);
      if (!mounted) return;
      setState(() {
        _nationalByYear[year] = result.entries;
        if (result.unavailable) {
          _yearStates[year] = _YearState.unavailable;
        } else {
          _loadedYears.add(year);
          _yearStates[year] = result.offlineFallback
              ? _YearState.offlineCache
              : (result.fromCache ? _YearState.fromCache : _YearState.ready);
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _yearStates[year] = _YearState.failed);
    } finally {
      _loadingYears.remove(year);
      if (mounted) setState(() {});
    }
  }

  /// Pindah ke bulan/tahun tertentu tanpa menekan panah berkali-kali.
  void _jumpTo(int year, int month) {
    final maxDay = DateUtils.getDaysInMonth(year, month);
    final day = _focusedDay.day > maxDay ? maxDay : _focusedDay.day;
    setState(() => _focusedDay = DateTime(year, month, day));
    _loadYear(year);
  }

  List<HolidayEntry> get _allHolidays => [
        ..._nationalByYear.values.expand((items) => items),
        ..._customHolidays,
      ];

  List<Object> _eventsForDay(DateTime day) {
    final normalized = DateUtils.dateOnly(day);
    final holidays = _allHolidays.where((item) => isSameDay(item.date, normalized));
    final tasks = _tasks.where((item) => isSameDay(item.deadline, normalized));
    final events = _agendaEvents.where((item) => isSameDay(item.date, normalized));
    return [...holidays, ...tasks, ...events];
  }

  List<HolidayEntry> _holidaysForSelectedDay() =>
      _allHolidays.where((item) => isSameDay(item.date, _selectedDay)).toList();

  List<TaskItem> _tasksForSelectedDay() =>
      _tasks.where((item) => isSameDay(item.deadline, _selectedDay)).toList();

  List<EventItem> _eventsForSelectedDay() =>
      _agendaEvents.where((item) => isSameDay(item.date, _selectedDay)).toList();

  Future<void> _saveCustomHoliday(HolidayEntry entry) async {
    final next = [..._customHolidays];
    final index = next.indexWhere((item) => item.id == entry.id);
    if (index >= 0) {
      next[index] = entry;
    } else {
      next.add(entry);
    }
    await LocalStorage.saveCustomHolidays(next);
    if (!mounted) return;
    setState(() => _customHolidays = next);
  }

  Future<void> _deleteCustomHoliday(HolidayEntry entry) async {
    final next = _customHolidays.where((item) => item.id != entry.id).toList();
    await LocalStorage.saveCustomHolidays(next);
    if (!mounted) return;
    setState(() => _customHolidays = next);
  }

  Future<void> _openHolidayEditor({HolidayEntry? existing}) async {
    final result = await showDialog<HolidayEntry>(
      context: context,
      builder: (_) => HolidayEditorDialog(
        initialDate: existing?.date ?? _selectedDay,
        existing: existing,
      ),
    );
    if (result != null) await _saveCustomHoliday(result);
  }

  Widget _buildJumpControls() {
    final years = AppConfig.yearOptions(_today);
    final focusedYear = years.contains(_focusedDay.year) ? _focusedDay.year : _today.year;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<int>(
                    isExpanded: true,
                    value: _focusedDay.month,
                    decoration: const InputDecoration(labelText: 'Bulan', isDense: true),
                    items: [
                      for (var month = 1; month <= 12; month++)
                        DropdownMenuItem(
                          value: month,
                          child: Text(DateFormat('MMMM', 'id_ID').format(DateTime(2000, month)), overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (month) {
                      if (month != null) _jumpTo(focusedYear, month);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<int>(
                    isExpanded: true,
                    value: focusedYear,
                    decoration: const InputDecoration(labelText: 'Tahun', isDense: true),
                    items: [for (final year in years) DropdownMenuItem(value: year, child: Text('$year'))],
                    onChanged: (year) {
                      if (year != null) _jumpTo(year, _focusedDay.month);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  onPressed: () => _jumpTo(_today.year, _today.month),
                  icon: const Icon(Icons.today, size: 18),
                  label: const Text('Kembali ke bulan ini'),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  onPressed: () => _jumpTo(_today.year, _focusedDay.month),
                  icon: const Icon(Icons.calendar_month, size: 18),
                  label: const Text('Kembali ke tahun ini'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildYearStatus() {
    final year = _focusedDay.year;
    final state = _yearStates[year];
    if (state == null) return const SizedBox.shrink();
    final style = TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant);
    final count = _nationalByYear[year]?.length ?? 0;
    switch (state) {
      case _YearState.loading:
        return Row(children: [
          const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: 8),
          Expanded(child: Text('Memuat hari libur nasional $year...', style: style)),
        ]);
      case _YearState.ready:
        return Text('$count hari libur nasional dimuat untuk $year.', style: style);
      case _YearState.fromCache:
        return Text('$count hari libur nasional $year (dari data tersimpan di perangkat).', style: style);
      case _YearState.offlineCache:
        return Text('Tidak dapat terhubung ke internet. Menampilkan data hari libur $year yang tersimpan di perangkat.', style: style);
      case _YearState.unavailable:
        return Row(children: [
          Expanded(child: Text('Data hari libur nasional untuk tahun $year belum tersedia dari API.', style: style)),
          TextButton(onPressed: () => _loadYear(year, forceRefresh: true), child: const Text('Coba lagi')),
        ]);
      case _YearState.failed:
        return Row(children: [
          Expanded(child: Text('Gagal memuat hari libur nasional $year. Periksa koneksi internet.', style: style.copyWith(color: Theme.of(context).colorScheme.error))),
          TextButton(onPressed: () => _loadYear(year, forceRefresh: true), child: const Text('Coba lagi')),
        ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final firstDay = DateTime(AppConfig.firstYear(_today), 1, 1);
    final lastDay = DateTime(AppConfig.lastYear(_today), 12, 31);
    final selectedHolidays = _holidaysForSelectedDay();
    final selectedTasks = _tasksForSelectedDay();
    final selectedEvents = _eventsForSelectedDay();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kalender & Hari Libur', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'Perbarui data API',
            onPressed: _loadingYear ? null : () => _loadYear(_focusedDay.year, forceRefresh: true),
            icon: _loadingYear
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.sync),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await _loadLocalData();
          await _loadYear(_focusedDay.year, forceRefresh: true);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
          children: [
            _buildJumpControls(),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: TableCalendar<Object>(
                  locale: 'id_ID',
                  firstDay: firstDay,
                  lastDay: lastDay,
                  focusedDay: _focusedDay,
                  selectedDayPredicate: (day) => isSameDay(day, _selectedDay),
                  eventLoader: _eventsForDay,
                  startingDayOfWeek: StartingDayOfWeek.monday,
                  calendarFormat: CalendarFormat.month,
                  availableCalendarFormats: const {CalendarFormat.month: 'Bulan'},
                  onDaySelected: (selected, focused) {
                    setState(() {
                      _selectedDay = DateUtils.dateOnly(selected);
                      _focusedDay = focused;
                    });
                  },
                  onPageChanged: (focused) {
                    setState(() => _focusedDay = focused);
                    _loadYear(focused.year);
                  },
                  calendarStyle: CalendarStyle(
                    outsideDaysVisible: false,
                    todayDecoration: BoxDecoration(color: Colors.blue.withValues(alpha: 0.18), shape: BoxShape.circle),
                    selectedDecoration: const BoxDecoration(color: Color(0xFF315CCB), shape: BoxShape.circle),
                    markerDecoration: const BoxDecoration(color: _campusColor, shape: BoxShape.circle),
                    markersMaxCount: 4,
                    weekendTextStyle: const TextStyle(color: Color(0xFFB24C57)),
                  ),
                  calendarBuilders: CalendarBuilders(
                    markerBuilder: (context, day, events) {
                      if (events.isEmpty) return const SizedBox.shrink();
                      final colors = <Color>[];
                      for (final event in events) {
                        if (event is HolidayEntry) {
                          colors.add(_holidayColor(event.kind));
                        } else if (event is TaskItem) {
                          colors.add(_taskColor);
                        } else if (event is EventItem) {
                          colors.add(_eventColor);
                        }
                      }
                      return Positioned(
                        bottom: 2,
                        child: Row(mainAxisSize: MainAxisSize.min, children: colors.take(4).map((color) => Container(
                          width: 5,
                          height: 5,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                        )).toList()),
                      );
                    },
                    defaultBuilder: (context, day, focused) {
                      final holidays = _eventsForDay(day).whereType<HolidayEntry>().toList();
                      if (holidays.isEmpty) return null;
                      final kind = holidays.any((item) => item.kind == HolidayKind.national)
                          ? HolidayKind.national
                          : (holidays.any((item) => item.kind == HolidayKind.campus) ? HolidayKind.campus : HolidayKind.personal);
                      final color = _holidayColor(kind);
                      return Container(
                        margin: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.13),
                          shape: BoxShape.circle,
                          border: Border.all(color: color, width: 1),
                        ),
                        alignment: Alignment.center,
                        child: Text('${day.day}', style: TextStyle(color: color, fontWeight: FontWeight.bold)),
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 14, runSpacing: 7, children: const [
              _Legend(color: _nationalColor, label: 'Libur nasional'),
              _Legend(color: _campusColor, label: 'Libur kampus'),
              _Legend(color: _personalColor, label: 'Libur pribadi'),
              _Legend(color: _taskColor, label: 'Deadline tugas'),
              _Legend(color: _eventColor, label: 'Event'),
            ]),
            const SizedBox(height: 10),
            _buildYearStatus(),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(child: Text(DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(_selectedDay), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold))),
                FilledButton.tonalIcon(
                  onPressed: () => _openHolidayEditor(),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Tambah libur'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (selectedHolidays.isEmpty && selectedTasks.isEmpty && selectedEvents.isEmpty)
              const _EmptyInfo(text: 'Tidak ada hari libur, deadline tugas, atau event pada tanggal ini.'),
            ...selectedHolidays.map((holiday) => _HolidayTile(
                  entry: holiday,
                  onEdit: holiday.editable ? () => _openHolidayEditor(existing: holiday) : null,
                  onDelete: holiday.editable ? () => _deleteCustomHoliday(holiday) : null,
                )),
            ...selectedTasks.map((task) => Card(
                  child: ListTile(
                    leading: const CircleAvatar(backgroundColor: Color(0xFFE7EEFF), child: Icon(Icons.assignment, color: _taskColor)),
                    title: Text(task.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('Deadline tugas · ${task.courseName}'),
                  ),
                )),
            ...selectedEvents.map((event) => Card(
                  child: ListTile(
                    leading: CircleAvatar(backgroundColor: _eventColor.withValues(alpha: 0.12), child: const Icon(Icons.event, color: _eventColor)),
                    title: Text(event.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${event.category.label}${event.startTime.isEmpty ? '' : ' · ${event.startTime}'} · ${event.mode.label}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EventDetailPage(event: event)));
                      if (mounted) _loadLocalData();
                    },
                  ),
                )),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  const _Legend({required this.color, required this.label});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle)), const SizedBox(width: 5), Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54))]);
}

class _EmptyInfo extends StatelessWidget {
  final String text;
  const _EmptyInfo({required this.text});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)), child: Text(text, style: const TextStyle(color: Colors.black54)));
}

class _HolidayTile extends StatelessWidget {
  final HolidayEntry entry;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  const _HolidayTile({required this.entry, this.onEdit, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final color = _holidayColor(entry.kind);
    final kindLabel = switch (entry.kind) {
      HolidayKind.national => 'Libur nasional · Nager API',
      HolidayKind.campus => 'Libur kampus',
      HolidayKind.personal => 'Libur pribadi',
    };
    return Card(
      child: ListTile(
        leading: CircleAvatar(backgroundColor: color.withValues(alpha: 0.12), child: Icon(Icons.celebration, color: color)),
        title: Text(entry.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('$kindLabel${entry.description.isEmpty ? '' : '\n${entry.description}'}'),
        isThreeLine: entry.description.isNotEmpty,
        trailing: onEdit == null ? null : PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'edit') onEdit?.call();
            if (value == 'delete') onDelete?.call();
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'edit', child: Text('Edit')),
            PopupMenuItem(value: 'delete', child: Text('Hapus')),
          ],
        ),
      ),
    );
  }
}

class HolidayEditorDialog extends StatefulWidget {
  final DateTime initialDate;
  final HolidayEntry? existing;
  const HolidayEditorDialog({super.key, required this.initialDate, this.existing});

  @override
  State<HolidayEditorDialog> createState() => _HolidayEditorDialogState();
}

class _HolidayEditorDialogState extends State<HolidayEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late DateTime _date;
  late HolidayKind _kind;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _descriptionController = TextEditingController(text: widget.existing?.description ?? '');
    _date = widget.existing?.date ?? widget.initialDate;
    _kind = widget.existing?.kind == HolidayKind.national ? HolidayKind.personal : (widget.existing?.kind ?? HolidayKind.campus);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Tambah hari libur' : 'Edit hari libur'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(controller: _nameController, decoration: const InputDecoration(labelText: 'Nama hari libur'), validator: (value) => value == null || value.trim().isEmpty ? 'Nama harus diisi.' : null),
            const SizedBox(height: 12),
            DropdownButtonFormField<HolidayKind>(
              value: _kind,
              decoration: const InputDecoration(labelText: 'Jenis'),
              items: const [
                DropdownMenuItem(value: HolidayKind.campus, child: Text('Libur kampus')),
                DropdownMenuItem(value: HolidayKind.personal, child: Text('Libur pribadi')),
              ],
              onChanged: (value) => setState(() => _kind = value ?? HolidayKind.campus),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Tanggal'),
              subtitle: Text(DateFormat('d MMMM yyyy', 'id_ID').format(_date)),
              trailing: const Icon(Icons.date_range),
              onTap: () async {
                final picked = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime(2040));
                if (picked != null) setState(() => _date = picked);
              },
            ),
            TextFormField(controller: _descriptionController, decoration: const InputDecoration(labelText: 'Keterangan (opsional)'), maxLines: 2),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(onPressed: () {
          if (!_formKey.currentState!.validate()) return;
          Navigator.pop(context, HolidayEntry(
            id: widget.existing?.id ?? 'local-${DateTime.now().microsecondsSinceEpoch}',
            date: DateUtils.dateOnly(_date),
            name: _nameController.text.trim(),
            description: _descriptionController.text.trim(),
            kind: _kind,
            editable: true,
          ));
        }, child: const Text('Simpan')),
      ],
    );
  }
}
