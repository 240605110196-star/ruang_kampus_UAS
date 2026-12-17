import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/legacy_migration.dart';
import '../services/notification_service.dart';
import '../services/profile_service.dart';
import 'calendar_page.dart';
import 'courses_page.dart';
import 'events/events_hub_page.dart';
import 'guides_page.dart';
import 'home_page.dart';
import 'profile_page.dart';
import 'tasks_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _prepareAccount();
  }

  /// Memuat profil akun, menawarkan impor data lama, lalu menjadwalkan ulang pengingat milik akun ini.
  Future<void> _prepareAccount() async {
    if (AuthService.instance.firebaseReady) {
      try {
        await ProfileService.ensureProfile();
      } catch (_) {}
      try {
        if (await LegacyMigration.shouldPrompt()) {
          if (mounted) await _offerLegacyImport();
        }
      } catch (_) {}
    }
    try {
      await NotificationService.instance.rescheduleAll();
    } catch (_) {}
  }

  Future<void> _offerLegacyImport() async {
    final choice = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Data lama ditemukan'),
        content: const Text(
          'Di perangkat ini masih ada jadwal kuliah, tugas, atau hari libur dari sebelum fitur akun. '
          'Impor ke akun yang sedang masuk? Setelah diimpor, data lama dihapus dari perangkat.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, 'discard'), child: const Text('Hapus data lama')),
          TextButton(onPressed: () => Navigator.pop(dialogContext, 'skip'), child: const Text('Nanti saja')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, 'import'), child: const Text('Impor')),
        ],
      ),
    );
    if (choice == 'import') {
      await LegacyMigration.importToAccount();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Data lama berhasil diimpor ke akunmu.')));
      }
    } else if (choice == 'discard') {
      await LegacyMigration.discardLegacy();
    } else {
      await LegacyMigration.markDecided();
    }
  }

  late final List<Widget> _pages = [
    HomePage(onNavigate: _navigate, onOpenProfile: _openProfile),
    const GuidesPage(),
    const CalendarPage(),
    const CoursesPage(),
    const TasksPage(),
    const EventsHubPage(),
  ];

  void _navigate(int index) {
    setState(() => _index = index.clamp(0, _pages.length - 1).toInt());
  }

  void _openProfile() {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ProfilePage()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pages[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _navigate,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Beranda'),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'Panduan'),
          NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Kalender'),
          NavigationDestination(icon: Icon(Icons.school_outlined), selectedIcon: Icon(Icons.school), label: 'Kuliah'),
          NavigationDestination(icon: Icon(Icons.assignment_outlined), selectedIcon: Icon(Icons.assignment), label: 'Tugas'),
          NavigationDestination(icon: Icon(Icons.event_outlined), selectedIcon: Icon(Icons.event), label: 'Event'),
        ],
      ),
    );
  }
}
