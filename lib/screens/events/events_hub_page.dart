import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/event_item.dart';
import '../../services/event_store.dart';
import '../event_sources_page.dart';
import 'event_detail_page.dart';
import 'event_input_page.dart';
import 'event_widgets.dart';

/// Tab "Event": agenda event pribadi + sumber event Malang (halaman lama tetap ada).
class EventsHubPage extends StatelessWidget {
  const EventsHubPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Event', style: TextStyle(fontWeight: FontWeight.bold)),
          bottom: const TabBar(tabs: [Tab(text: 'Agenda saya'), Tab(text: 'Sumber event')]),
        ),
        body: const TabBarView(children: [
          _AgendaTab(),
          EventSourcesPage(embedded: true),
        ]),
      ),
    );
  }
}

enum _StatusFilter { upcoming, all, done, favorite }

class _AgendaTab extends StatefulWidget {
  const _AgendaTab();

  @override
  State<_AgendaTab> createState() => _AgendaTabState();
}

class _AgendaTabState extends State<_AgendaTab> with AutomaticKeepAliveClientMixin {
  List<EventItem> _events = [];
  bool _loading = true;
  _StatusFilter _status = _StatusFilter.upcoming;
  EventCategory? _category;
  DateTimeRange? _range;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final events = await EventStore.loadEvents();
    if (!mounted) return;
    setState(() {
      _events = events;
      _loading = false;
    });
  }

  List<EventItem> get _filtered {
    final today = DateUtils.dateOnly(DateTime.now());
    final items = _events.where((event) {
      switch (_status) {
        case _StatusFilter.upcoming:
          if (event.isDone || event.dateOnly.isBefore(today)) return false;
        case _StatusFilter.done:
          if (!event.isDone) return false;
        case _StatusFilter.favorite:
          if (!event.isFavorite) return false;
        case _StatusFilter.all:
          break;
      }
      if (_category != null && event.category != _category) return false;
      final range = _range;
      if (range != null) {
        final day = event.dateOnly;
        if (day.isBefore(DateUtils.dateOnly(range.start)) || day.isAfter(DateUtils.dateOnly(range.end))) return false;
      }
      return true;
    }).toList();
    return items;
  }

  Future<void> _openInput() async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const EventInputPage()));
    if (saved == true) _load();
  }

  Future<void> _openDetail(EventItem event) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EventDetailPage(event: event)));
    if (mounted) _load();
  }

  Future<void> _toggleFavorite(EventItem event) async {
    final updated = event.copyWith(isFavorite: !event.isFavorite);
    setState(() => _events = [for (final item in _events) item.id == event.id ? updated : item]);
    await EventStore.saveEvent(updated);
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2, 1, 1),
      lastDate: DateTime(now.year + 10, 12, 31),
      initialDateRange: _range,
      helpText: 'Pilih rentang tanggal event',
    );
    if (picked != null) setState(() => _range = picked);
  }

  String get _emptyText {
    final filtering = _category != null || _range != null || _status != _StatusFilter.upcoming;
    if (_events.isEmpty) return 'Belum ada event di agendamu. Tambahkan dari poster, teks WhatsApp, atau isi manual.';
    if (filtering) return 'Tidak ada event yang cocok dengan filter ini.';
    return 'Tidak ada event mendatang. Tambahkan event baru atau ubah filter.';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final items = _filtered;
    final rangeLabel = _range == null
        ? 'Rentang tanggal'
        : '${DateFormat('d MMM', 'id_ID').format(_range!.start)} - ${DateFormat('d MMM yyyy', 'id_ID').format(_range!.end)}';

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openInput,
        icon: const Icon(Icons.add),
        label: const Text('Tambah event'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 96),
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final entry in const {
                    _StatusFilter.upcoming: 'Mendatang',
                    _StatusFilter.all: 'Semua',
                    _StatusFilter.favorite: 'Favorit',
                    _StatusFilter.done: 'Selesai',
                  }.entries)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(entry.value),
                        selected: _status == entry.key,
                        onSelected: (_) => setState(() => _status = entry.key),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<EventCategory?>(
                    isExpanded: true,
                    value: _category,
                    decoration: const InputDecoration(labelText: 'Kategori', isDense: true),
                    items: [
                      const DropdownMenuItem<EventCategory?>(value: null, child: Text('Semua kategori')),
                      for (final category in EventCategory.values)
                        DropdownMenuItem<EventCategory?>(value: category, child: Text(category.label, overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (value) => setState(() => _category = value),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _pickRange,
                  icon: const Icon(Icons.date_range, size: 18),
                  label: Text(rangeLabel, overflow: TextOverflow.ellipsis),
                ),
                if (_range != null)
                  IconButton(tooltip: 'Hapus filter tanggal', onPressed: () => setState(() => _range = null), icon: const Icon(Icons.close, size: 18)),
              ],
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else if (items.isEmpty)
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                child: Column(
                  children: [
                    const Icon(Icons.event_available_outlined, size: 40, color: Colors.black26),
                    const SizedBox(height: 10),
                    Text(_emptyText, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(onPressed: _openInput, icon: const Icon(Icons.add), label: const Text('Tambah event')),
                  ],
                ),
              )
            else
              for (final event in items)
                EventCard(event: event, onTap: () => _openDetail(event), onToggleFavorite: () => _toggleFavorite(event)),
          ],
        ),
      ),
    );
  }
}
