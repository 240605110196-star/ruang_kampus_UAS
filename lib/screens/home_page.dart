import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/event_store.dart';
import '../services/local_storage.dart';
import '../services/user_session.dart';

class HomePage extends StatefulWidget {
  final ValueChanged<int> onNavigate;
  final VoidCallback onOpenProfile;
  const HomePage({super.key, required this.onNavigate, required this.onOpenProfile});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _courseCount = 0;
  int _taskCount = 0;
  int _eventCount = 0;

  @override
  void initState() {
    super.initState();
    _loadCounts();
  }

  Future<void> _loadCounts() async {
    final courses = await LocalStorage.loadCourses();
    final tasks = await LocalStorage.loadTasks();
    final events = await EventStore.loadEvents();
    final today = DateUtils.dateOnly(DateTime.now());
    if (!mounted) return;
    setState(() {
      _eventCount = events.where((event) => !event.isDone && !event.dateOnly.isBefore(today)).length;
      _courseCount = courses.length;
      _taskCount = tasks.where((task) => task.status != 'submitted' && task.status != 'graded').length;
    });
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final greeting = today.hour < 11 ? 'Selamat pagi' : today.hour < 15 ? 'Selamat siang' : today.hour < 18 ? 'Selamat sore' : 'Selamat malam';
    return Scaffold(
      appBar: AppBar(
        title: const Text('RuangKampus', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [IconButton(tooltip: 'Profil', onPressed: widget.onOpenProfile, icon: const Icon(Icons.account_circle_outlined))],
      ),
      body: RefreshIndicator(
        onRefresh: _loadCounts,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF315CCB), Color(0xFF6E83E8)]),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ValueListenableBuilder<UserProfile?>(
                    valueListenable: UserSession.instance.profile,
                    builder: (context, profile, _) {
                      final name = (profile?.displayName ?? '').trim();
                      return Text(name.isEmpty ? greeting : '$greeting, $name', style: const TextStyle(color: Colors.white70, fontSize: 15));
                    },
                  ),
                  const SizedBox(height: 6),
                  const Text('Atur kegiatan kuliahmu\ndalam satu tempat.', style: TextStyle(color: Colors.white, fontSize: 25, height: 1.2, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 18),
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    _countPill(Icons.school, '$_courseCount mata kuliah'),
                    _countPill(Icons.assignment, '$_taskCount tugas aktif'),
                    _countPill(Icons.event, '$_eventCount event mendatang'),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text('Fitur utama', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            _featureCard(context, icon: Icons.menu_book, color: const Color(0xFF8664C8), title: 'Panduan Mahasiswa', subtitle: 'Pelajari panduan dasar kehidupan kampus dan layanan akademik.', onTap: () => widget.onNavigate(1)),
            const SizedBox(height: 10),
            _featureCard(context, icon: Icons.calendar_month, color: const Color(0xFFCA4B54), title: 'Kalender & Hari Libur', subtitle: 'Lihat tanggal dalam sebulan dan tandai hari libur nasional, kampus, atau pribadi.', onTap: () => widget.onNavigate(2)),
            const SizedBox(height: 10),
            _featureCard(context, icon: Icons.picture_as_pdf, color: const Color(0xFF3976C9), title: 'Impor Jadwal KRS', subtitle: 'Ambil jadwal kuliah dari PDF KRS, periksa hasilnya, lalu simpan.', onTap: () => widget.onNavigate(3)),
            const SizedBox(height: 10),
            _featureCard(context, icon: Icons.assignment_turned_in, color: const Color(0xFF2F8A69), title: 'Manajemen Tugas', subtitle: 'Pilih mata kuliah, gunakan saran deadline, dan atur pengingat.', onTap: () => widget.onNavigate(4)),
            const SizedBox(height: 10),
            _featureCard(context, icon: Icons.explore, color: const Color(0xFF8664C8), title: 'Agenda & Sumber Event', subtitle: 'Simpan event dari poster atau teks WhatsApp, atau temukan portal kegiatan lokal di Malang.', onTap: () => widget.onNavigate(5)),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: const Color(0xFFFFF4DA), borderRadius: BorderRadius.circular(16)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.info_outline, color: Color(0xFF9B6A17)),
                const SizedBox(width: 10),
                Expanded(child: Text(AuthService.instance.firebaseReady ? 'Data jadwal, tugas, agenda, dan libur tambahan tersimpan di akunmu dan tetap bisa dibuka saat offline. Hari libur nasional diambil dari internet dan dapat diperbarui saat online.' : 'Mode lokal: data jadwal, tugas, dan libur tambahan disimpan di perangkat ini. Hari libur nasional diambil dari internet dan dapat diperbarui saat online.', style: const TextStyle(color: Color(0xFF755016), height: 1.4))),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _countPill(IconData icon, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(30)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 16, color: Colors.white), const SizedBox(width: 6), Text(label, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600))]),
      );

  Widget _featureCard(BuildContext context, {required IconData icon, required Color color, required String title, required String subtitle, required VoidCallback onTap}) =>
      Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              CircleAvatar(radius: 25, backgroundColor: color.withValues(alpha: 0.12), child: Icon(icon, color: color)),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)), const SizedBox(height: 4), Text(subtitle, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12, height: 1.35))])),
              const Icon(Icons.chevron_right, color: Colors.grey),
            ]),
          ),
        ),
      );
}
