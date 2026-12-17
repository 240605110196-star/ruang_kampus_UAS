import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/course.dart';
import '../models/task_item.dart';
import '../services/local_storage.dart';
import '../services/notification_service.dart';

class TasksPage extends StatefulWidget {
  const TasksPage({super.key});

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  List<TaskItem> _tasks = [];
  List<Course> _courses = [];
  bool _loading = true;
  String _filter = 'Aktif';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final tasks = await LocalStorage.loadTasks();
    final courses = await LocalStorage.loadCourses();
    if (!mounted) return;
    setState(() {
      _tasks = tasks;
      _courses = courses;
      _loading = false;
    });
  }

  List<TaskItem> get _visibleTasks {
    final items = [..._tasks];
    items.sort((a, b) => a.deadline.compareTo(b.deadline));
    if (_filter == 'Aktif') return items.where((task) => task.status != 'submitted' && task.status != 'graded').toList();
    if (_filter == 'Selesai') return items.where((task) => task.status == 'submitted' || task.status == 'graded').toList();
    return items;
  }

  Future<void> _saveAll(List<TaskItem> tasks) async {
    await LocalStorage.saveTasks(tasks);
    if (!mounted) return;
    setState(() => _tasks = tasks);
    await NotificationService.instance.rescheduleAll();
  }

  Future<void> _addTask() async {
    final task = await showDialog<TaskItem>(context: context, builder: (_) => TaskEditorDialog(courses: _courses));
    if (task == null) return;
    await _saveAll([..._tasks, task]);
  }

  Future<void> _editTask(TaskItem task) async {
    final updated = await showDialog<TaskItem>(context: context, builder: (_) => TaskEditorDialog(courses: _courses, existing: task));
    if (updated == null) return;
    await _saveAll(_tasks.map((item) => item.id == task.id ? updated : item).toList());
  }

  Future<void> _changeStatus(TaskItem task, String status) async {
    final updated = task.copyWith(status: status);
    await _saveAll(_tasks.map((item) => item.id == task.id ? updated : item).toList());
    if (!mounted) return;
    final message = status == 'submitted' ? 'Tugas ditandai sudah dikumpulkan.' : 'Status tugas diperbarui.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _duplicateTask(TaskItem task) async {
    final copy = task.copyWith(
      id: 'task-${DateTime.now().microsecondsSinceEpoch}',
      title: '${task.title} (salinan)',
      deadline: task.deadline.add(const Duration(days: 7)),
      status: 'todo',
    );
    await _saveAll([..._tasks, copy]);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tugas diduplikasi untuk pekan berikutnya. Periksa kembali deadline-nya.')));
  }

  Future<void> _deleteTask(TaskItem task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus tugas?'),
        content: Text('Tugas "${task.title}" akan dihapus dari agenda.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus'))],
      ),
    );
    if (confirmed != true) return;
    await _saveAll(_tasks.where((item) => item.id != task.id).toList());
  }

  @override
  Widget build(BuildContext context) {
    final activeCount = _tasks.where((task) => task.status != 'submitted' && task.status != 'graded').length;
    return Scaffold(
      appBar: AppBar(title: const Text('Manajemen Tugas', style: TextStyle(fontWeight: FontWeight.bold))),
      floatingActionButton: FloatingActionButton.extended(onPressed: _addTask, icon: const Icon(Icons.add), label: const Text('Tambah tugas')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF2E856C), Color(0xFF65AD90)]),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(children: [
                      const Icon(Icons.assignment_turned_in, color: Colors.white, size: 34),
                      const SizedBox(width: 14),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Tugas yang perlu diperhatikan', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)), const SizedBox(height: 4), Text('$activeCount tugas belum selesai', style: const TextStyle(color: Colors.white70))])),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'Aktif', label: Text('Belum selesai')),
                      ButtonSegment(value: 'Semua', label: Text('Semua')),
                      ButtonSegment(value: 'Selesai', label: Text('Selesai')),
                    ],
                    selected: {_filter},
                    onSelectionChanged: (value) => setState(() => _filter = value.first),
                    showSelectedIcon: false,
                  ),
                  const SizedBox(height: 16),
                  if (_visibleTasks.isEmpty)
                    const _EmptyTasks()
                  else
                    ..._visibleTasks.map((task) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _TaskCard(
                            task: task,
                            onEdit: () => _editTask(task),
                            onDelete: () => _deleteTask(task),
                            onDuplicate: () => _duplicateTask(task),
                            onStatusChanged: (status) => _changeStatus(task, status),
                          ),
                        )),
                ],
              ),
            ),
    );
  }
}

class _EmptyTasks extends StatelessWidget {
  const _EmptyTasks();
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(26),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: const Column(children: [Icon(Icons.task_alt, size: 44, color: Colors.black38), SizedBox(height: 10), Text('Belum ada tugas', style: TextStyle(fontWeight: FontWeight.bold)), SizedBox(height: 6), Text('Tekan Tambah tugas untuk mencatat tugas dan deadline kuliah.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54))]),
      );
}

class _TaskCard extends StatelessWidget {
  final TaskItem task;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onDuplicate;
  final ValueChanged<String> onStatusChanged;
  const _TaskCard({required this.task, required this.onEdit, required this.onDelete, required this.onDuplicate, required this.onStatusChanged});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final completed = task.status == 'submitted' || task.status == 'graded';
    final overdue = !completed && task.deadline.isBefore(now);
    final dateLabel = DateFormat('EEE, d MMM yyyy · HH:mm', 'id_ID').format(task.deadline);
    final statusLabel = switch (task.status) {
      'doing' => 'Sedang dikerjakan',
      'submitted' => 'Sudah dikumpulkan',
      'graded' => 'Sudah dinilai',
      _ => 'Belum dikerjakan',
    };
    final statusColor = completed ? const Color(0xFF27815F) : overdue ? const Color(0xFFC23D4C) : const Color(0xFFB57A21);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(task.courseName, style: const TextStyle(color: Color(0xFF315CCB), fontWeight: FontWeight.bold, fontSize: 12)),
              const SizedBox(height: 4),
              Text(task.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ])),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'edit') onEdit();
                if (value == 'duplicate') onDuplicate();
                if (value == 'delete') onDelete();
              },
              itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('Edit')), PopupMenuItem(value: 'duplicate', child: Text('Duplikat untuk minggu depan')), PopupMenuItem(value: 'delete', child: Text('Hapus'))],
            ),
          ]),
          const SizedBox(height: 10),
          Row(children: [const Icon(Icons.schedule, size: 17, color: Colors.black54), const SizedBox(width: 7), Expanded(child: Text('Deadline: $dateLabel', style: const TextStyle(fontSize: 12, color: Colors.black87)))]),
          if (task.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(task.description, style: const TextStyle(color: Colors.black54, fontSize: 12)),
          ],
          const SizedBox(height: 12),
          // Wrap agar tombol aksi turun ke baris berikutnya di layar sempit
          // (sebelumnya Row menyebabkan RIGHT OVERFLOWED).
          Wrap(
            spacing: 6,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(30)), child: Text(overdue ? 'Terlambat' : statusLabel, style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold))),
              if (!completed) ...[
                if (task.status == 'todo')
                  TextButton(style: TextButton.styleFrom(visualDensity: VisualDensity.compact), onPressed: () => onStatusChanged('doing'), child: const Text('Mulai dikerjakan')),
                TextButton.icon(style: TextButton.styleFrom(visualDensity: VisualDensity.compact), onPressed: () => onStatusChanged('submitted'), icon: const Icon(Icons.check, size: 17), label: const Text('Sudah dikumpulkan')),
              ] else
                TextButton(style: TextButton.styleFrom(visualDensity: VisualDensity.compact), onPressed: () => onStatusChanged('todo'), child: const Text('Aktifkan lagi')),
            ],
          ),
        ]),
      ),
    );
  }
}

class TaskEditorDialog extends StatefulWidget {
  final List<Course> courses;
  final TaskItem? existing;
  const TaskEditorDialog({super.key, required this.courses, this.existing});

  @override
  State<TaskEditorDialog> createState() => _TaskEditorDialogState();
}

class _TaskEditorDialogState extends State<TaskEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _manualCourse;
  String? _courseId;
  late DateTime _deadline;
  late TimeOfDay _time;
  bool _remindOneDay = true;
  bool _remindTwoHours = true;

  @override
  void initState() {
    super.initState();
    final old = widget.existing;
    _title = TextEditingController(text: old?.title ?? '');
    _description = TextEditingController(text: old?.description ?? '');
    _manualCourse = TextEditingController(text: old?.courseName ?? '');
    final oldCourseExists = old != null && widget.courses.any((course) => course.id == old.courseId);
    _courseId = old == null
        ? (widget.courses.isNotEmpty ? widget.courses.first.id : null)
        : (oldCourseExists ? old.courseId : null);
    _deadline = old?.deadline ?? _suggestDate(_selectedCourse);
    _time = old == null ? const TimeOfDay(hour: 23, minute: 59) : TimeOfDay.fromDateTime(old.deadline);
    _remindOneDay = old?.remindOneDay ?? true;
    _remindTwoHours = old?.remindTwoHours ?? true;
  }

  Course? get _selectedCourse {
    for (final item in widget.courses) {
      if (item.id == _courseId) return item;
    }
    return null;
  }

  DateTime _suggestDate(Course? course) {
    final now = DateTime.now();
    final weekday = course?.weekday ?? now.weekday;
    var daysAhead = (weekday - now.weekday) % 7;
    if (daysAhead == 0) daysAhead = 7;
    final date = DateTime(now.year, now.month, now.day + daysAhead);
    return DateTime(date.year, date.month, date.day, 23, 59);
  }

  void _applySuggestion() {
    setState(() {
      _deadline = _suggestDate(_selectedCourse);
      _time = const TimeOfDay(hour: 23, minute: 59);
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _manualCourse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasCourses = widget.courses.isNotEmpty;
    return AlertDialog(
      title: Text(widget.existing == null ? 'Tambah tugas kuliah' : 'Edit tugas kuliah'),
      content: SizedBox(
        width: 500,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(controller: _title, decoration: const InputDecoration(labelText: 'Nama tugas'), validator: (value) => value == null || value.trim().isEmpty ? 'Nama tugas wajib diisi.' : null),
              if (widget.existing == null) ...[
                const SizedBox(height: 7),
                Align(alignment: Alignment.centerLeft, child: Text('Isi cepat:', style: TextStyle(fontSize: 12, color: Colors.black54))),
                const SizedBox(height: 5),
                Wrap(spacing: 6, runSpacing: 2, children: [
                  ActionChip(label: const Text('Tugas mingguan'), onPressed: () => setState(() => _title.text = 'Tugas mingguan')),
                  ActionChip(label: const Text('Laporan praktikum'), onPressed: () => setState(() => _title.text = 'Laporan praktikum')),
                  ActionChip(label: const Text('Proyek / presentasi'), onPressed: () => setState(() => _title.text = 'Proyek / presentasi')),
                ]),
              ],
              const SizedBox(height: 12),
              if (hasCourses)
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: _courseId ?? '',
                  decoration: const InputDecoration(labelText: 'Mata kuliah'),
                  items: [
                    ...widget.courses.map((course) => DropdownMenuItem(value: course.id, child: Text(course.name, overflow: TextOverflow.ellipsis))),
                    const DropdownMenuItem(value: '', child: Text('Mata kuliah lain (isi manual)', overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _courseId = (value == null || value.isEmpty) ? null : value;
                      if (_selectedCourse != null) {
                        _deadline = _suggestDate(_selectedCourse);
                      }
                    });
                  },
                ),
              if (!hasCourses || _courseId == null)
                TextFormField(
                  controller: _manualCourse,
                  decoration: const InputDecoration(labelText: 'Mata kuliah'),
                  validator: (value) => _selectedCourse == null && (value == null || value.trim().isEmpty)
                      ? 'Masukkan nama mata kuliah.'
                      : null,
                ),
              const SizedBox(height: 12),
              TextFormField(controller: _description, decoration: const InputDecoration(labelText: 'Deskripsi (opsional)'), maxLines: 2),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFEAF0FF), borderRadius: BorderRadius.circular(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Saran deadline cepat', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF284A9B))),
                  const SizedBox(height: 5),
                  const Text('Isi otomatis ke hari kuliah yang sama pada minggu berikutnya. Tanggal dan jam tetap bisa kamu ubah.', style: TextStyle(fontSize: 12, color: Color(0xFF45609B))),
                  Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: _selectedCourse != null ? _applySuggestion : null, icon: const Icon(Icons.auto_awesome, size: 17), label: const Text('Gunakan saran'))),
                ]),
              ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today),
                title: const Text('Tanggal deadline'),
                subtitle: Text(DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(_deadline)),
                onTap: () async {
                  final picked = await showDatePicker(context: context, initialDate: _deadline, firstDate: DateTime(2020), lastDate: DateTime(2040));
                  if (picked != null) setState(() => _deadline = DateTime(picked.year, picked.month, picked.day, _time.hour, _time.minute));
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.access_time),
                title: const Text('Jam deadline'),
                subtitle: Text(_time.format(context)),
                onTap: () async {
                  final picked = await showTimePicker(context: context, initialTime: _time);
                  if (picked != null) setState(() {
                    _time = picked;
                    _deadline = DateTime(_deadline.year, _deadline.month, _deadline.day, picked.hour, picked.minute);
                  });
                },
              ),
              const Divider(),
              CheckboxListTile(contentPadding: EdgeInsets.zero, title: const Text('Ingatkan 1 hari sebelumnya'), value: _remindOneDay, onChanged: (value) => setState(() => _remindOneDay = value ?? false)),
              CheckboxListTile(contentPadding: EdgeInsets.zero, title: const Text('Ingatkan 2 jam sebelumnya'), value: _remindTwoHours, onChanged: (value) => setState(() => _remindTwoHours = value ?? false)),
            ]),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(onPressed: _save, child: const Text('Simpan tugas')),
      ],
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final course = _selectedCourse;
    final courseName = course?.name ?? _manualCourse.text.trim();
    Navigator.pop(context, TaskItem(
      id: widget.existing?.id ?? 'task-${DateTime.now().microsecondsSinceEpoch}',
      title: _title.text.trim(),
      courseId: course?.id ?? '',
      courseName: courseName,
      description: _description.text.trim(),
      deadline: DateTime(_deadline.year, _deadline.month, _deadline.day, _time.hour, _time.minute),
      status: widget.existing?.status ?? 'todo',
      remindOneDay: _remindOneDay,
      remindTwoHours: _remindTwoHours,
    ));
  }
}
