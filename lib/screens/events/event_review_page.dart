import 'dart:io';

import 'package:flutter/material.dart';

import '../../models/event_item.dart';
import '../../services/auth_service.dart';
import '../../services/event_parser.dart';
import '../../services/event_store.dart';
import '../../services/notification_service.dart';
import 'event_widgets.dart';

/// Halaman Review Informasi Event. Dipakai untuk hasil OCR/WhatsApp/manual (event baru)
/// dan untuk mengedit event yang sudah ada. Event TIDAK disimpan otomatis.
class EventReviewPage extends StatefulWidget {
  final ParsedEvent? parsed;
  final EventItem? existing;
  final EventSource source;
  final String? posterPath;

  const EventReviewPage({super.key, this.parsed, this.existing, this.source = EventSource.manual, this.posterPath});

  @override
  State<EventReviewPage> createState() => _EventReviewPageState();
}

class _EventReviewPageState extends State<EventReviewPage> {
  late final TextEditingController _title;
  late final TextEditingController _location;
  late final TextEditingController _platform;
  late final TextEditingController _registrationLink;
  late final TextEditingController _meetingLink;
  late final TextEditingController _organizer;
  late final TextEditingController _description;

  EventCategory? _category;
  EventMode? _mode;
  DateTime? _date;
  String _startTime = '';
  String _endTime = '';
  DateTime? _deadline;
  int _remindMinutes = 1440;
  bool _remindDeadline = true;
  bool _saving = false;
  late final EventSource _source;

  ParsedEvent? get _parsed => widget.parsed;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final p = widget.parsed;
    _source = e?.source ?? widget.source;
    _title = TextEditingController(text: e?.title ?? p?.title ?? '');
    _location = TextEditingController(text: e?.location ?? p?.location ?? '');
    _platform = TextEditingController(text: e?.onlinePlatform ?? p?.onlinePlatform ?? '');
    _registrationLink = TextEditingController(text: e?.registrationLink ?? p?.registrationLink ?? '');
    _meetingLink = TextEditingController(text: e?.meetingLink ?? p?.meetingLink ?? '');
    _organizer = TextEditingController(text: e?.organizer ?? p?.organizer ?? '');
    _description = TextEditingController(text: e?.description ?? p?.description ?? '');
    _category = e?.category ?? p?.category;
    _mode = e?.mode ?? p?.mode;
    _date = e?.date ?? p?.date;
    _startTime = e?.startTime ?? p?.startTime ?? '';
    _endTime = e?.endTime ?? p?.endTime ?? '';
    _deadline = e?.registrationDeadline ?? p?.registrationDeadline;
    _remindMinutes = e?.remindBeforeMinutes ?? 1440;
    _remindDeadline = e?.remindRegistrationDeadline ?? true;
    if (_mode == EventMode.online) _location.clear();
    for (final c in [_title, _location, _platform, _registrationLink, _meetingLink, _organizer, _description]) {
      c.addListener(_refresh);
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final c in [_title, _location, _platform, _registrationLink, _meetingLink, _organizer, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  // ----------------------------------------------------------------- Validasi

  bool get _needsLocation => _mode == EventMode.offline || _mode == EventMode.hybrid;

  List<String> get _missing => [
        if (_title.text.trim().isEmpty) 'Judul acara',
        if (_date == null) 'Tanggal acara',
        if (_category == null) 'Kategori acara',
        if (_mode == null) 'Jenis pelaksanaan (offline/online/hybrid)',
        if (_needsLocation && _location.text.trim().isEmpty) 'Lokasi acara',
      ];

  String? get _timeError {
    final start = parseHm(_startTime);
    final end = parseHm(_endTime);
    if (_endTime.isNotEmpty && _startTime.isEmpty) return 'Isi jam mulai terlebih dahulu.';
    if (start != null && end != null && (end.$1 * 60 + end.$2) <= (start.$1 * 60 + start.$2)) {
      return 'Jam selesai harus setelah jam mulai.';
    }
    return null;
  }

  bool get _canSave => !_saving && _missing.isEmpty && _timeError == null;

  // -------------------------------------------------------------------- Aksi

  Future<void> _pickDate({required bool deadline}) async {
    final initial = (deadline ? _deadline : _date) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2050),
      helpText: deadline ? 'Pilih deadline pendaftaran' : 'Pilih tanggal acara',
    );
    if (picked == null) return;
    setState(() {
      if (deadline) {
        _deadline = DateUtils.dateOnly(picked);
      } else {
        _date = DateUtils.dateOnly(picked);
      }
    });
  }

  Future<void> _pickTime({required bool isStart}) async {
    final current = parseHm(isStart ? _startTime : _endTime);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current?.$1 ?? 8, minute: current?.$2 ?? 0),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (picked == null) return;
    setState(() {
      final value = formatHm(picked.hour, picked.minute);
      if (isStart) {
        _startTime = value;
      } else {
        _endTime = value;
      }
    });
  }

  void _clearAll() {
    setState(() {
      for (final c in [_title, _location, _platform, _registrationLink, _meetingLink, _organizer, _description]) {
        c.clear();
      }
      _category = null;
      _mode = null;
      _date = null;
      _startTime = '';
      _endTime = '';
      _deadline = null;
    });
  }

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() => _saving = true);
    final now = DateTime.now();
    final existing = widget.existing;
    final online = _mode == EventMode.online;
    final event = EventItem(
      id: existing?.id ?? EventStore.newId(),
      ownerUid: AuthService.instance.uid ?? '',
      title: _title.text.trim(),
      category: _category!,
      date: DateUtils.dateOnly(_date!),
      startTime: _startTime,
      endTime: _endTime,
      mode: _mode!,
      location: online ? '' : _location.text.trim(), // Online: lokasi fisik dikosongkan
      onlinePlatform: _platform.text.trim(),
      registrationLink: _registrationLink.text.trim(),
      meetingLink: _meetingLink.text.trim(),
      organizer: _organizer.text.trim(),
      description: _description.text.trim(),
      source: _source,
      registrationDeadline: _deadline,
      remindBeforeMinutes: _remindMinutes,
      remindRegistrationDeadline: _remindDeadline,
      isDone: existing?.isDone ?? false,
      isFavorite: existing?.isFavorite ?? false,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    try {
      final synced = await EventStore.saveEvent(event);
      try {
        await NotificationService.instance.scheduleEventReminders(event);
      } catch (_) {}
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(synced ? 'Event disimpan ke agendamu.' : 'Event tersimpan di perangkat dan akan disinkronkan saat online.'),
      ));
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Event belum dapat disimpan. Coba lagi.')));
    }
  }

  // ------------------------------------------------------------------- Tampilan

  InputDecoration _decoration(String label, TextEditingController controller, {String? hint, String? helper}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helper,
      suffixIcon: controller.text.isEmpty
          ? null
          : IconButton(tooltip: 'Hapus isi kolom', icon: const Icon(Icons.close, size: 18), onPressed: controller.clear),
    );
  }

  @override
  Widget build(BuildContext context) {
    final missing = _missing;
    final timeError = _timeError;
    final notes = _parsed?.notes ?? const <String>[];
    final isEdit = widget.existing != null;
    final rawText = _parsed?.rawText ?? '';
    final online = _mode == EventMode.online;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit event' : 'Review informasi event', style: const TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          if (!isEdit) TextButton(onPressed: _clearAll, child: const Text('Kosongkan')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 120),
        children: [
          if (!isEdit)
            _Banner(
              color: const Color(0xFFE7F5F7),
              icon: Icons.fact_check_outlined,
              text: 'Periksa hasil pembacaan di bawah. Semua kolom bisa diperbaiki, dan event baru disimpan hanya setelah kamu menekan Simpan.',
            ),
          if (widget.posterPath != null && !isEdit) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 180),
                child: Image.file(File(widget.posterPath!), fit: BoxFit.cover, width: double.infinity, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
            ),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 10),
            _Banner(
              color: const Color(0xFFFFF7E6),
              icon: Icons.info_outline,
              text: notes.join('\n'),
            ),
          ],
          if (missing.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0xFFFFF1F2), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE9A3AB))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Event belum bisa disimpan. Lengkapi informasi berikut:', style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFFB83243))),
                  const SizedBox(height: 6),
                  for (final item in missing)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 1),
                      child: Row(children: [
                        const Text('•  ', style: TextStyle(color: Color(0xFFB83243))),
                        Expanded(child: Text(item, style: const TextStyle(color: Color(0xFFB83243)))),
                      ]),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          TextField(controller: _title, textCapitalization: TextCapitalization.sentences, decoration: _decoration('Judul event *', _title)),
          const SizedBox(height: 12),
          DropdownButtonFormField<EventCategory?>(
            isExpanded: true,
            value: _category,
            decoration: const InputDecoration(labelText: 'Kategori *'),
            items: [
              for (final category in EventCategory.values)
                DropdownMenuItem<EventCategory?>(value: category, child: Text(category.label, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (value) => setState(() => _category = value),
          ),
          const SizedBox(height: 12),
          _PickerTile(
            label: 'Tanggal pelaksanaan *',
            value: _date == null ? null : eventDateText(_date!),
            placeholder: _parsed?.dateHint == null ? 'Pilih tanggal' : 'Terbaca: ${_parsed!.dateHint} (pilih tanggal lengkap)',
            icon: Icons.event,
            onTap: () => _pickDate(deadline: false),
            onClear: _date == null ? null : () => setState(() => _date = null),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _PickerTile(
                  label: 'Jam mulai',
                  value: _startTime.isEmpty ? null : _startTime,
                  placeholder: 'Belum diisi',
                  icon: Icons.schedule,
                  onTap: () => _pickTime(isStart: true),
                  onClear: _startTime.isEmpty ? null : () => setState(() => _startTime = ''),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PickerTile(
                  label: 'Jam selesai',
                  value: _endTime.isEmpty ? null : _endTime,
                  placeholder: 'Belum diisi',
                  icon: Icons.schedule_outlined,
                  onTap: () => _pickTime(isStart: false),
                  onClear: _endTime.isEmpty ? null : () => setState(() => _endTime = ''),
                ),
              ),
            ],
          ),
          if (timeError != null)
            Padding(padding: const EdgeInsets.only(top: 6, left: 4), child: Text(timeError, style: const TextStyle(color: Color(0xFFB83243), fontSize: 12))),
          if (_startTime.isEmpty && _endTime.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 6, left: 4),
              child: Text('Jam belum terdeteksi/diisi. Kolom jam bersifat opsional.', style: TextStyle(fontSize: 12, color: Colors.black54)),
            ),
          const SizedBox(height: 14),
          const Text('Jenis pelaksanaan *', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final mode in EventMode.values)
                ChoiceChip(
                  label: Text(mode.label),
                  selected: _mode == mode,
                  onSelected: (_) => setState(() {
                    _mode = mode;
                    if (mode == EventMode.online) _location.clear();
                  }),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _location,
            enabled: !online,
            decoration: _decoration(
              online ? 'Lokasi fisik (tidak diperlukan untuk event online)' : (_needsLocation ? 'Lokasi *' : 'Lokasi'),
              _location,
              helper: _mode == null ? 'Pilih jenis pelaksanaan terlebih dahulu.' : null,
            ),
          ),
          const SizedBox(height: 12),
          TextField(controller: _platform, decoration: _decoration('Platform online (Zoom, Google Meet, ...)', _platform)),
          const SizedBox(height: 12),
          TextField(controller: _meetingLink, keyboardType: TextInputType.url, decoration: _decoration('Link pertemuan online', _meetingLink)),
          const SizedBox(height: 12),
          TextField(controller: _registrationLink, keyboardType: TextInputType.url, decoration: _decoration('Link pendaftaran', _registrationLink)),
          const SizedBox(height: 12),
          _PickerTile(
            label: 'Deadline pendaftaran',
            value: _deadline == null ? null : eventDateText(_deadline!),
            placeholder: 'Belum diisi',
            icon: Icons.how_to_reg_outlined,
            onTap: () => _pickDate(deadline: true),
            onClear: _deadline == null ? null : () => setState(() => _deadline = null),
          ),
          const SizedBox(height: 12),
          TextField(controller: _organizer, decoration: _decoration('Penyelenggara', _organizer)),
          const SizedBox(height: 12),
          TextField(controller: _description, minLines: 2, maxLines: 5, decoration: _decoration('Deskripsi singkat', _description)),
          const SizedBox(height: 12),
          InputDecorator(
            decoration: const InputDecoration(labelText: 'Sumber informasi'),
            child: Text(_source.label),
          ),
          const SizedBox(height: 16),
          const Text('Pengingat', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            isExpanded: true,
            value: kEventReminderOptions.contains(_remindMinutes) ? _remindMinutes : 1440,
            decoration: const InputDecoration(labelText: 'Ingatkan sebelum event dimulai'),
            items: [for (final minutes in kEventReminderOptions) DropdownMenuItem(value: minutes, child: Text(eventReminderLabel(minutes)))],
            onChanged: (value) => setState(() => _remindMinutes = value ?? 1440),
          ),
          if (_deadline != null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ingatkan deadline pendaftaran'),
              subtitle: const Text('Pagi hari sebelum batas pendaftaran.'),
              value: _remindDeadline,
              onChanged: (value) => setState(() => _remindDeadline = value),
            ),
          if (rawText.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Card(
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  title: const Text('Teks hasil OCR / teks asli', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: const Text('Untuk membandingkan dengan hasil pembacaan.', style: TextStyle(fontSize: 12)),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [Align(alignment: Alignment.centerLeft, child: SelectableText(rawText, style: const TextStyle(fontSize: 12.5, height: 1.4)))],
                ),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, -2))]),
          child: Row(
            children: [
              OutlinedButton(onPressed: _saving ? null : () => Navigator.of(context).pop(false), child: const Text('Batal')),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _canSave ? _save : null,
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  icon: _saving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                      : const Icon(Icons.save_outlined),
                  label: Text(isEdit ? 'Simpan perubahan' : 'Simpan ke agenda'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String text;
  const _Banner({required this.color, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: Colors.black54),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5, height: 1.4))),
          ],
        ),
      );
}

class _PickerTile extends StatelessWidget {
  final String label;
  final String? value;
  final String placeholder;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _PickerTile({required this.label, required this.value, required this.placeholder, required this.icon, required this.onTap, this.onClear});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 20),
          suffixIcon: onClear == null ? null : IconButton(tooltip: 'Hapus', icon: const Icon(Icons.close, size: 18), onPressed: onClear),
        ),
        child: Text(
          value ?? placeholder,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: value == null ? Colors.black45 : Colors.black87, fontSize: 14),
        ),
      ),
    );
  }
}
