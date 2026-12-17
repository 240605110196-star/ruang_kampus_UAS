import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/course.dart';
import '../services/krs_pdf_service.dart';
import '../services/local_storage.dart';
import '../services/notification_service.dart';

class CoursesPage extends StatefulWidget {
  const CoursesPage({super.key});

  @override
  State<CoursesPage> createState() => _CoursesPageState();
}

class _CoursesPageState extends State<CoursesPage> {
  List<Course> _courses = [];
  bool _loading = true;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final courses = await LocalStorage.loadCourses();
    if (!mounted) return;
    setState(() {
      _courses = courses;
      _loading = false;
    });
  }

  Future<void> _saveAll(List<Course> courses) async {
    courses.sort((a, b) {
      final day = a.weekday.compareTo(b.weekday);
      return day != 0 ? day : a.startTime.compareTo(b.startTime);
    });
    await LocalStorage.saveCourses(courses);
    if (!mounted) return;
    setState(() => _courses = courses);
    await NotificationService.instance.rescheduleAll();
  }

  Future<void> _addManual() async {
    final course = await showDialog<Course>(context: context, builder: (_) => const CourseEditorDialog());
    if (course == null) return;
    await _saveAll([..._courses, course]);
  }

  Future<void> _editCourse(Course course) async {
    final edited = await showDialog<Course>(context: context, builder: (_) => CourseEditorDialog(existing: course));
    if (edited == null) return;
    final next = _courses.map((item) => item.id == course.id ? edited : item).toList();
    await _saveAll(next);
  }

  Future<void> _deleteCourse(Course course) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus mata kuliah?'),
        content: Text('Jadwal ${course.name} akan dihapus. Tugas yang sudah dibuat tidak ikut dihapus.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus'))],
      ),
    );
    if (confirmed != true) return;
    await NotificationService.instance.cancelCourseReminder(course);
    await _saveAll(_courses.where((item) => item.id != course.id).toList());
  }

  Future<void> _importPdf() async {
    setState(() => _importing = true);
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final Uint8List? bytes = result.files.single.bytes;
      if (bytes == null || bytes.isEmpty) {
        throw Exception('File PDF tidak dapat dibaca dari penyimpanan perangkat.');
      }

      final parsed = await KrsPdfService().parse(bytes);
      if (!mounted) return;
      if (parsed.courses.isEmpty) {
        await showDialog<void>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Jadwal belum terbaca'),
            content: const Text('PDF berhasil dibuka, tetapi format tabelnya belum cocok dengan pembaca KRS ini. Coba PDF hasil unduhan/cetak SIAKAD yang teksnya bisa dipilih, bukan PDF hasil scan. Kamu masih bisa menambahkan mata kuliah secara manual.'),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Mengerti'))],
          ),
        );
        return;
      }

      final reviewed = await showDialog<List<Course>>(
        context: context,
        barrierDismissible: false,
        builder: (_) => KrsReviewDialog(
          courses: parsed.courses,
          semester: parsed.semester,
          academicYear: parsed.academicYear,
        ),
      );
      if (reviewed == null || reviewed.isEmpty) return;

      final merged = [..._courses];
      var added = 0;
      for (final course in reviewed) {
        final duplicate = merged.any((item) => item.code == course.code && item.weekday == course.weekday && item.startTime == course.startTime && item.section == course.section);
        if (!duplicate) {
          merged.add(course);
          added++;
        }
      }
      await _saveAll(merged);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$added jadwal mata kuliah berhasil diimpor.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal mengimpor PDF: $error')));
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Jadwal Kuliah', style: TextStyle(fontWeight: FontWeight.bold))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(color: const Color(0xFFE9EFFF), borderRadius: BorderRadius.circular(18)),
                    child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(Icons.picture_as_pdf, color: Color(0xFF315CCB), size: 28),
                      SizedBox(width: 12),
                      Expanded(child: Text('Impor PDF KRS untuk mengisi daftar mata kuliah. Periksa hasil pembacaan sebelum menyimpan karena format PDF setiap kampus bisa berbeda.', style: TextStyle(color: Color(0xFF284A9B), height: 1.4))),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _importing ? null : _importPdf,
                    icon: _importing ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.upload_file),
                    label: Text(_importing ? 'Membaca PDF...' : 'Impor Jadwal dari PDF KRS'),
                  ),
                  const SizedBox(height: 9),
                  OutlinedButton.icon(onPressed: _addManual, icon: const Icon(Icons.add), label: const Text('Tambah Mata Kuliah Manual')),
                  const SizedBox(height: 22),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Flexible(child: Text('Mata kuliah tersimpan', overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold))), const SizedBox(width: 8), Text('${_courses.length} mata kuliah', style: const TextStyle(color: Colors.black54, fontSize: 12))]),
                  const SizedBox(height: 10),
                  if (_courses.isEmpty)
                    const _EmptyCourses()
                  else
                    ..._courses.map((course) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              leading: CircleAvatar(backgroundColor: const Color(0xFFE9EFFF), child: Text('${course.credits}', style: const TextStyle(color: Color(0xFF315CCB), fontWeight: FontWeight.bold))),
                              title: Text(course.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Padding(padding: const EdgeInsets.only(top: 5), child: Text('${course.code}\n${course.weekdayName}, ${course.startTime}–${course.endTime}\n${course.room.isEmpty ? 'Ruang belum diisi' : course.room} · Kelas ${course.section.isEmpty ? '-' : course.section}', style: const TextStyle(height: 1.45))),
                              isThreeLine: true,
                              trailing: PopupMenuButton<String>(
                                onSelected: (value) {
                                  if (value == 'edit') _editCourse(course);
                                  if (value == 'delete') _deleteCourse(course);
                                },
                                itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('Edit')), PopupMenuItem(value: 'delete', child: Text('Hapus'))],
                              ),
                            ),
                          ),
                        )),
                ],
              ),
            ),
    );
  }
}

class _EmptyCourses extends StatelessWidget {
  const _EmptyCourses();
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: const Column(children: [Icon(Icons.school_outlined, size: 42, color: Colors.black38), SizedBox(height: 10), Text('Belum ada mata kuliah', style: TextStyle(fontWeight: FontWeight.bold)), SizedBox(height: 5), Text('Impor PDF KRS atau tambahkan mata kuliah secara manual.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54))]),
      );
}

class KrsReviewDialog extends StatefulWidget {
  final List<Course> courses;
  final String semester;
  final String academicYear;
  const KrsReviewDialog({super.key, required this.courses, required this.semester, required this.academicYear});

  @override
  State<KrsReviewDialog> createState() => _KrsReviewDialogState();
}

class _KrsReviewDialogState extends State<KrsReviewDialog> {
  late List<Course> _courses;
  @override
  void initState() {
    super.initState();
    _courses = [...widget.courses];
  }

  Future<void> _edit(int index) async {
    final edited = await showDialog<Course>(context: context, builder: (_) => CourseEditorDialog(existing: _courses[index]));
    if (edited != null) setState(() => _courses[index] = edited);
  }

  @override
  Widget build(BuildContext context) {
    final academicLabel = [widget.semester, widget.academicYear].where((item) => item.isNotEmpty).join(' ');
    return AlertDialog(
      title: const Text('Periksa hasil impor KRS'),
      content: SizedBox(
        width: 520,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${_courses.length} jadwal terbaca${academicLabel.isEmpty ? '' : ' · $academicLabel'}. Periksa nama, hari, waktu, kelas, dan ruang sebelum menyimpan.', style: const TextStyle(fontSize: 13, color: Colors.black54)),
          const SizedBox(height: 10),
          SizedBox(
            height: 360,
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: _courses.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final course = _courses[index];
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(course.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${course.code} · ${course.weekdayName} ${course.startTime}–${course.endTime} · ${course.room}', maxLines: 2),
                  trailing: IconButton(onPressed: () => _edit(index), icon: const Icon(Icons.edit_outlined)),
                );
              },
            ),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(context, _courses), child: const Text('Simpan jadwal')),
      ],
    );
  }
}

class CourseEditorDialog extends StatefulWidget {
  final Course? existing;
  const CourseEditorDialog({super.key, this.existing});

  @override
  State<CourseEditorDialog> createState() => _CourseEditorDialogState();
}

class _CourseEditorDialogState extends State<CourseEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _code;
  late final TextEditingController _name;
  late final TextEditingController _credits;
  late final TextEditingController _lecturer;
  late final TextEditingController _start;
  late final TextEditingController _end;
  late final TextEditingController _section;
  late final TextEditingController _room;
  late int _weekday;

  @override
  void initState() {
    super.initState();
    final item = widget.existing;
    _code = TextEditingController(text: item?.code ?? '');
    _name = TextEditingController(text: item?.name ?? '');
    _credits = TextEditingController(text: '${item?.credits ?? 2}');
    _lecturer = TextEditingController(text: item?.lecturer ?? '');
    _start = TextEditingController(text: item?.startTime ?? '08:00');
    _end = TextEditingController(text: item?.endTime ?? '10:00');
    _section = TextEditingController(text: item?.section ?? '');
    _room = TextEditingController(text: item?.room ?? '');
    _weekday = item?.weekday ?? 1;
  }

  @override
  void dispose() {
    for (final controller in [_code, _name, _credits, _lecturer, _start, _end, _section, _room]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Tambah mata kuliah' : 'Edit mata kuliah'),
      content: SizedBox(
        width: 500,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _field(_name, 'Nama mata kuliah', required: true),
              _field(_code, 'Kode mata kuliah'),
              _field(_credits, 'SKS', keyboard: TextInputType.number),
              _field(_lecturer, 'Dosen'),
              DropdownButtonFormField<int>(
                value: _weekday,
                decoration: const InputDecoration(labelText: 'Hari kuliah'),
                items: Course.weekdayNames.entries.map((entry) => DropdownMenuItem(value: entry.key, child: Text(entry.value))).toList(),
                onChanged: (value) => setState(() => _weekday = value ?? 1),
              ),
              const SizedBox(height: 12),
              Row(children: [Expanded(child: _field(_start, 'Mulai (HH:mm)')), const SizedBox(width: 8), Expanded(child: _field(_end, 'Selesai (HH:mm)'))]),
              _field(_section, 'Kelas'),
              _field(_room, 'Ruang'),
            ]),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(onPressed: _save, child: const Text('Simpan')),
      ],
    );
  }

  Widget _field(TextEditingController controller, String label, {bool required = false, TextInputType? keyboard}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextFormField(
          controller: controller,
          keyboardType: keyboard,
          decoration: InputDecoration(labelText: label),
          validator: required ? (value) => value == null || value.trim().isEmpty ? 'Bagian ini wajib diisi.' : null : null,
        ),
      );

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final timePattern = RegExp(r'^([01]?\d|2[0-3]):[0-5]\d$');
    if (!timePattern.hasMatch(_start.text.trim()) || !timePattern.hasMatch(_end.text.trim())) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Format jam harus HH:mm, contoh 08:00.')));
      return;
    }
    final old = widget.existing;
    Navigator.pop(context, Course(
      id: old?.id ?? 'course-${DateTime.now().microsecondsSinceEpoch}',
      code: _code.text.trim(),
      name: _name.text.trim(),
      credits: int.tryParse(_credits.text.trim()) ?? 0,
      lecturer: _lecturer.text.trim(),
      weekday: _weekday,
      startTime: _start.text.trim(),
      endTime: _end.text.trim(),
      section: _section.text.trim(),
      room: _room.text.trim(),
      semester: old?.semester ?? '',
      academicYear: old?.academicYear ?? '',
    ));
  }
}
