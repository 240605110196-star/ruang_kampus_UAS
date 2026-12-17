import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/event_item.dart';
import '../../services/event_store.dart';
import '../../services/notification_service.dart';
import 'event_review_page.dart';
import 'event_widgets.dart';

class EventDetailPage extends StatefulWidget {
  final EventItem event;
  const EventDetailPage({super.key, required this.event});

  @override
  State<EventDetailPage> createState() => _EventDetailPageState();
}

class _EventDetailPageState extends State<EventDetailPage> {
  late EventItem _event = widget.event;

  Future<void> _persist(EventItem updated) async {
    setState(() => _event = updated);
    await EventStore.saveEvent(updated);
    try {
      await NotificationService.instance.scheduleEventReminders(updated);
    } catch (_) {}
  }

  Future<void> _toggleFavorite() => _persist(_event.copyWith(isFavorite: !_event.isFavorite));

  Future<void> _toggleDone() async {
    final updated = _event.copyWith(isDone: !_event.isDone);
    await _persist(updated);
    if (updated.isDone) {
      try {
        await NotificationService.instance.cancelEventReminders(updated);
      } catch (_) {}
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(updated.isDone ? 'Event ditandai selesai.' : 'Event diaktifkan kembali.')));
    }
  }

  Future<void> _edit() async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => EventReviewPage(existing: _event)));
    if (saved == true && mounted) {
      final fresh = (await EventStore.loadEvents()).where((item) => item.id == _event.id);
      if (fresh.isNotEmpty && mounted) setState(() => _event = fresh.first);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus event?'),
        content: Text('"${_event.title}" akan dihapus dari agendamu beserta pengingatnya.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB83243)),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await NotificationService.instance.cancelEventReminders(_event);
    } catch (_) {}
    await EventStore.deleteEvent(_event.id);
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _open(String value) async {
    var text = value.trim();
    if (!text.startsWith('http://') && !text.startsWith('https://')) text = 'https://$text';
    final uri = Uri.tryParse(text);
    final messenger = ScaffoldMessenger.of(context);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      messenger.showSnackBar(const SnackBar(content: Text('Link tidak valid.')));
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) messenger.showSnackBar(const SnackBar(content: Text('Link tidak dapat dibuka pada perangkat ini.')));
  }

  @override
  Widget build(BuildContext context) {
    final e = _event;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail event', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: e.isFavorite ? 'Hapus dari favorit' : 'Simpan sebagai favorit',
            onPressed: _toggleFavorite,
            icon: Icon(e.isFavorite ? Icons.star : Icons.star_border, color: e.isFavorite ? const Color(0xFFE59A2F) : null),
          ),
          IconButton(tooltip: 'Edit', onPressed: _edit, icon: const Icon(Icons.edit_outlined)),
          IconButton(tooltip: 'Hapus', onPressed: _delete, icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: kEventColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(eventCategoryIcon(e.category), size: 18, color: kEventColor),
                  const SizedBox(width: 6),
                  Expanded(child: Text(e.category.label, style: const TextStyle(color: kEventColor, fontWeight: FontWeight.w600))),
                  if (e.isDone)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: const Color(0xFF2E8B67), borderRadius: BorderRadius.circular(20)),
                      child: const Text('Selesai', style: TextStyle(color: Colors.white, fontSize: 11.5)),
                    ),
                ]),
                const SizedBox(height: 8),
                Text(e.title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Row(icon: Icons.event, label: 'Tanggal', value: eventDateText(e.date)),
                  _Row(icon: Icons.schedule, label: 'Waktu', value: eventTimeText(e)),
                  _Row(icon: Icons.place_outlined, label: 'Pelaksanaan', value: eventPlaceText(e)),
                  if (e.mode != EventMode.offline && e.onlinePlatform.isNotEmpty) _Row(icon: Icons.videocam_outlined, label: 'Platform', value: e.onlinePlatform),
                  if (e.organizer.isNotEmpty) _Row(icon: Icons.apartment_outlined, label: 'Penyelenggara', value: e.organizer),
                  if (e.registrationDeadline != null) _Row(icon: Icons.how_to_reg_outlined, label: 'Deadline daftar', value: eventDateText(e.registrationDeadline!)),
                  _Row(icon: Icons.notifications_outlined, label: 'Pengingat', value: eventReminderLabel(e.remindBeforeMinutes)),
                  _Row(icon: Icons.source_outlined, label: 'Sumber', value: e.source.label),
                ],
              ),
            ),
          ),
          if (e.description.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [const Text('Deskripsi', style: TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 6), Text(e.description)],
                ),
              ),
            ),
          if (e.registrationLink.isNotEmpty || e.meetingLink.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Tautan', style: TextStyle(fontWeight: FontWeight.bold)),
                    if (e.registrationLink.isNotEmpty) _LinkRow(label: 'Pendaftaran', url: e.registrationLink, onOpen: _open),
                    if (e.meetingLink.isNotEmpty) _LinkRow(label: 'Pertemuan online', url: e.meetingLink, onOpen: _open),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _toggleDone,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            icon: Icon(e.isDone ? Icons.undo : Icons.check_circle_outline),
            label: Text(e.isDone ? 'Aktifkan lagi' : 'Tandai selesai'),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _Row({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 19, color: Colors.black45),
            const SizedBox(width: 10),
            SizedBox(width: 104, child: Text(label, style: const TextStyle(fontSize: 12.5, color: Colors.black54))),
            Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
          ],
        ),
      );
}

class _LinkRow extends StatelessWidget {
  final String label;
  final String url;
  final ValueChanged<String> onOpen;
  const _LinkRow({required this.label, required this.url, required this.onOpen});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                  Text(url, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF315CCB))),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Salin',
              icon: const Icon(Icons.copy, size: 18),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: url));
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tautan disalin.')));
              },
            ),
            IconButton(tooltip: 'Buka', icon: const Icon(Icons.open_in_new, size: 18), onPressed: () => onOpen(url)),
          ],
        ),
      );
}
