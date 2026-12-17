import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalProfilePage extends StatefulWidget {
  const LocalProfilePage({super.key});

  @override
  State<LocalProfilePage> createState() => _LocalProfilePageState();
}

class _LocalProfilePageState extends State<LocalProfilePage> {
  String _name = 'Mahasiswa RuangKampus';
  String _program = 'Program studi belum diisi';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _name = prefs.getString('profile_name') ?? _name;
      _program = prefs.getString('profile_program') ?? _program;
      _loading = false;
    });
  }

  Future<void> _editProfile() async {
    final nameController = TextEditingController(text: _name);
    final programController = TextEditingController(text: _program == 'Program studi belum diisi' ? '' : _program);
    final result = await showDialog<List<String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit profil'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Nama tampilan')),
            const SizedBox(height: 10),
            TextField(controller: programController, decoration: const InputDecoration(labelText: 'Program studi')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, [nameController.text.trim(), programController.text.trim()]), child: const Text('Simpan')),
        ],
      ),
    );
    nameController.dispose();
    programController.dispose();
    if (result == null) return;

    final prefs = await SharedPreferences.getInstance();
    final name = result[0].isEmpty ? 'Mahasiswa RuangKampus' : result[0];
    final program = result[1].isEmpty ? 'Program studi belum diisi' : result[1];
    await prefs.setString('profile_name', name);
    await prefs.setString('profile_program', program);
    if (!mounted) return;
    setState(() {
      _name = name;
      _program = program;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const SizedBox(height: 20),
                const CircleAvatar(
                  radius: 48,
                  backgroundColor: Color(0xFFE9EFFF),
                  child: Icon(Icons.person, size: 54, color: Color(0xFF315CCB)),
                ),
                const SizedBox(height: 16),
                Center(child: Text(_name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold))),
                const SizedBox(height: 5),
                Center(child: Text(_program, style: const TextStyle(color: Colors.black54))),
                const SizedBox(height: 18),
                FilledButton.icon(onPressed: _editProfile, icon: const Icon(Icons.edit), label: const Text('Edit profil')),
                const SizedBox(height: 28),
                const Card(
                  child: ListTile(
                    leading: Icon(Icons.info_outline, color: Color(0xFF315CCB)),
                    title: Text('Tentang RuangKampus'),
                    subtitle: Text('Aplikasi pendamping mahasiswa untuk panduan kampus, kalender, jadwal kuliah, tugas, dan sumber kegiatan Malang.'),
                  ),
                ),
                const Card(
                  child: ListTile(
                    leading: Icon(Icons.storage_outlined, color: Color(0xFF315CCB)),
                    title: Text('Penyimpanan data'),
                    subtitle: Text('Profil, jadwal, tugas, dan hari libur tambahan disimpan secara lokal di perangkat ini.'),
                  ),
                ),
                const Card(
                  child: ListTile(
                    leading: Icon(Icons.verified_outlined, color: Color(0xFF315CCB)),
                    title: Text('Versi aplikasi'),
                    subtitle: Text('RuangKampus 1.0.0'),
                  ),
                ),
              ],
            ),
    );
  }
}
