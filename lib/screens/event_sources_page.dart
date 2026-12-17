import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

class EventSourcesPage extends StatefulWidget {
  /// Bila true, halaman ditampilkan di dalam tab (tanpa AppBar sendiri).
  final bool embedded;
  const EventSourcesPage({super.key, this.embedded = false});

  @override
  State<EventSourcesPage> createState() => _EventSourcesPageState();
}

class _EventSourcesPageState extends State<EventSourcesPage> {
  late Future<List<Map<String, dynamic>>> _sources;

  @override
  void initState() {
    super.initState();
    _sources = _loadSources();
  }

  Future<List<Map<String, dynamic>>> _loadSources() async {
    final raw = await rootBundle.loadString('assets/data/malang_event_sources.json');
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
  }

  Future<void> _open(String value) async {
    final uri = Uri.tryParse(value);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Link tidak dapat dibuka pada perangkat ini.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.embedded ? null : AppBar(title: const Text('Event Malang', style: TextStyle(fontWeight: FontWeight.bold))),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _sources,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Text('Gagal membaca sumber event: ${snapshot.error}'));
          final sources = snapshot.data ?? [];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF315CCB), Color(0xFF7187E9)]), borderRadius: BorderRadius.circular(18)),
                child: const Text('Jelajahi kegiatan di Kota Malang', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 12),
              const Text('RuangKampus menyediakan pintasan ke sumber informasi kegiatan. Daftar ini bukan agregator live; periksa tanggal, ketersediaan tiket, dan status pendaftaran di situs penyelenggara.', style: TextStyle(color: Colors.black54, height: 1.45)),
              const SizedBox(height: 18),
              ...sources.map((source) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${source['category'] ?? 'Kegiatan'}', style: const TextStyle(color: Color(0xFF315CCB), fontSize: 12, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 5),
                          Text('${source['name'] ?? ''}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 7),
                          Text('${source['description'] ?? ''}', style: const TextStyle(color: Colors.black54, height: 1.4)),
                          const SizedBox(height: 10),
                          Row(children: [
                            Expanded(child: Text('${source['url'] ?? ''}', style: const TextStyle(color: Colors.blue, fontSize: 11), maxLines: 2, overflow: TextOverflow.ellipsis)),
                            const SizedBox(width: 8),
                            FilledButton.tonalIcon(onPressed: () => _open('${source['url']}'), icon: const Icon(Icons.open_in_new, size: 16), label: const Text('Buka')),
                          ]),
                          Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: '${source['url']}'));
                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Alamat sumber disalin.')));
                          }, icon: const Icon(Icons.copy, size: 15), label: const Text('Salin link'))),
                        ]),
                      ),
                    ),
                  )),
            ],
          );
        },
      ),
    );
  }
}
