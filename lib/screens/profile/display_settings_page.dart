import 'package:flutter/material.dart';

import '../../services/user_session.dart';

class DisplaySettingsPage extends StatelessWidget {
  const DisplaySettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = DisplaySettings.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan tampilan', style: TextStyle(fontWeight: FontWeight.bold))),
      body: ValueListenableBuilder<double>(
        valueListenable: settings.textScale,
        builder: (context, scale, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Ukuran teks', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    SegmentedButton<double>(
                      segments: const [
                        ButtonSegment(value: 0.9, label: Text('Kecil')),
                        ButtonSegment(value: 1.0, label: Text('Normal')),
                        ButtonSegment(value: 1.15, label: Text('Besar')),
                      ],
                      selected: {scale},
                      onSelectionChanged: (selection) => settings.setTextScale(selection.first),
                    ),
                    const SizedBox(height: 14),
                    const Text('Contoh: Jadwal kuliah hari ini dimulai pukul 07.20 WIB.'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Pengaturan ini disimpan di perangkat ini. Tema gelap belum tersedia karena sebagian besar halaman RuangKampus masih memakai warna terang.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}
