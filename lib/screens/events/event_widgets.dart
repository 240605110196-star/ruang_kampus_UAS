import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/event_item.dart';

const Color kEventColor = Color(0xFF1C9AA8);

IconData eventCategoryIcon(EventCategory category) => switch (category) {
      EventCategory.seminar => Icons.record_voice_over_outlined,
      EventCategory.workshop => Icons.build_outlined,
      EventCategory.beasiswa => Icons.card_giftcard_outlined,
      EventCategory.lomba => Icons.emoji_events_outlined,
      EventCategory.pelatihan => Icons.school_outlined,
      EventCategory.webinar => Icons.videocam_outlined,
      EventCategory.konferensi => Icons.groups_outlined,
      EventCategory.programMahasiswa => Icons.workspace_premium_outlined,
      EventCategory.pertukaranMahasiswa => Icons.flight_takeoff_outlined,
      EventCategory.organisasi => Icons.diversity_3_outlined,
      EventCategory.lainnya => Icons.event_outlined,
    };

String eventDateText(DateTime date) => DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(date);

String eventTimeText(EventItem event) {
  if (event.startTime.isEmpty) return 'Jam belum diisi';
  if (event.endTime.isEmpty) return '${event.startTime} WIB';
  return '${event.startTime} - ${event.endTime} WIB';
}

String eventPlaceText(EventItem event) {
  switch (event.mode) {
    case EventMode.online:
      return event.onlinePlatform.isEmpty ? 'Online' : 'Online · ${event.onlinePlatform}';
    case EventMode.hybrid:
      return event.location.isEmpty ? 'Hybrid' : 'Hybrid · ${event.location}';
    case EventMode.offline:
      return event.location.isEmpty ? 'Offline' : event.location;
  }
}

/// Kartu ringkas satu event pada daftar agenda.
class EventCard extends StatelessWidget {
  final EventItem event;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  const EventCard({super.key, required this.event, required this.onTap, required this.onToggleFavorite});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 54,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(color: kEventColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                child: Column(
                  children: [
                    Text('${event.date.day}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: kEventColor)),
                    Text(DateFormat('MMM', 'id_ID').format(event.date), style: const TextStyle(fontSize: 11, color: kEventColor)),
                    Text('${event.date.year}', style: const TextStyle(fontSize: 10, color: Colors.black45)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(eventCategoryIcon(event.category), size: 14, color: Colors.black54),
                        const SizedBox(width: 4),
                        Expanded(child: Text(event.category.label, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: Colors.black54))),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      event.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        decoration: event.isDone ? TextDecoration.lineThrough : null,
                        color: event.isDone ? Colors.black45 : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('${eventTimeText(event)} · ${eventPlaceText(event)}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                    if (event.isDone)
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Text('Selesai', style: TextStyle(fontSize: 11.5, color: Color(0xFF236F54), fontWeight: FontWeight.w600)),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: event.isFavorite ? 'Hapus dari favorit' : 'Simpan sebagai favorit',
                visualDensity: VisualDensity.compact,
                onPressed: onToggleFavorite,
                icon: Icon(event.isFavorite ? Icons.star : Icons.star_border, color: event.isFavorite ? const Color(0xFFE59A2F) : Colors.black38),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
