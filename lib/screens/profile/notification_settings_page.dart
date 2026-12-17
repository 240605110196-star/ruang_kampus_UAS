import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../../services/notification_service.dart';
import '../../services/profile_service.dart';
import '../../services/user_session.dart';

class NotificationSettingsPage extends StatelessWidget {
  const NotificationSettingsPage({super.key});

  Future<void> _update(BuildContext context, UserProfile profile, NotificationPreferences prefs) async {
    try {
      await ProfileService.update(profile.copyWith(notificationPreferences: prefs));
      await NotificationService.instance.rescheduleAll();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pengaturan belum dapat disimpan. Coba lagi.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan notifikasi', style: TextStyle(fontWeight: FontWeight.bold))),
      body: ValueListenableBuilder<UserProfile?>(
        valueListenable: UserSession.instance.profile,
        builder: (context, profile, _) {
          if (profile == null) return const Center(child: Text('Profil belum dimuat.'));
          final prefs = profile.notificationPreferences;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text('Pengingat kelas', style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: const Text('30 menit sebelum kuliah dimulai.'),
                      value: prefs.classReminders,
                      onChanged: (value) => _update(context, profile, prefs.copyWith(classReminders: value)),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('Pengingat tugas', style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: const Text('Menjelang deadline tugas kuliah.'),
                      value: prefs.taskReminders,
                      onChanged: (value) => _update(context, profile, prefs.copyWith(taskReminders: value)),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('Pengingat event', style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: const Text('Sebelum event dimulai dan deadline pendaftaran.'),
                      value: prefs.eventReminders,
                      onChanged: (value) => _update(context, profile, prefs.copyWith(eventReminders: value)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Pengaturan ini berlaku untuk akunmu. Izin notifikasi Android tetap diatur lewat pengaturan sistem.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          );
        },
      ),
    );
  }
}
