import 'package:flutter/material.dart';

import '../../config/app_config.dart';
import '../../models/user_profile.dart';
import '../../services/auth_service.dart';
import '../../services/profile_service.dart';
import '../auth/auth_widgets.dart';

class EditProfilePage extends StatefulWidget {
  final UserProfile profile;
  const EditProfilePage({super.key, required this.profile});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController = TextEditingController(text: widget.profile.displayName);
  late final TextEditingController _facultyController = TextEditingController(text: widget.profile.faculty);
  late final TextEditingController _programController = TextEditingController(text: widget.profile.studyProgram);
  late int? _semester = widget.profile.semester;
  late int? _entryYear = widget.profile.entryYear;
  late final Set<String> _interests = {...widget.profile.interests};
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _facultyController.dispose();
    _programController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final updated = widget.profile.copyWith(
      displayName: _nameController.text.trim(),
      faculty: _facultyController.text.trim(),
      studyProgram: _programController.text.trim(),
      semester: _semester,
      entryYear: _entryYear,
      interests: _interests.toList(),
    );
    try {
      final synced = await ProfileService.update(updated);
      await AuthService.instance.updateDisplayName(updated.displayName);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(synced ? 'Profil disimpan.' : 'Profil tersimpan di perangkat dan akan disinkronkan saat online.'),
      ));
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profil belum dapat disimpan. Coba lagi.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentYear = DateTime.now().year;
    final yearSet = {for (var year = currentYear; year >= currentYear - 12; year--) year};
    if (_entryYear != null) yearSet.add(_entryYear!);
    final entryYears = yearSet.toList()..sort((a, b) => b.compareTo(a));

    return Scaffold(
      appBar: AppBar(title: const Text('Edit profil', style: TextStyle(fontWeight: FontWeight.bold))),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nama tampilan', prefixIcon: Icon(Icons.person_outline)),
              validator: (value) {
                final text = (value ?? '').trim();
                if (text.isEmpty) return 'Nama harus diisi.';
                if (text.length < 2) return 'Nama minimal 2 karakter.';
                if (text.length > 60) return 'Nama maksimal 60 karakter.';
                return null;
              },
            ),
            const SizedBox(height: 12),
            InputDecorator(
              decoration: const InputDecoration(labelText: 'Email'),
              child: Text(widget.profile.email, style: const TextStyle(color: Colors.black54)),
            ),
            const SizedBox(height: 16),
            const Text('Data opsional — boleh dikosongkan', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            TextFormField(controller: _facultyController, decoration: const InputDecoration(labelText: 'Fakultas')),
            const SizedBox(height: 12),
            TextFormField(controller: _programController, decoration: const InputDecoration(labelText: 'Program studi')),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    isExpanded: true,
                    value: _semester,
                    decoration: const InputDecoration(labelText: 'Semester'),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('Tidak diisi')),
                      for (var i = 1; i <= 14; i++) DropdownMenuItem<int?>(value: i, child: Text('Semester $i')),
                    ],
                    onChanged: (value) => setState(() => _semester = value),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    isExpanded: true,
                    value: _entryYear,
                    decoration: const InputDecoration(labelText: 'Tahun masuk'),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('Tidak diisi')),
                      for (final year in entryYears) DropdownMenuItem<int?>(value: year, child: Text('$year')),
                    ],
                    onChanged: (value) => setState(() => _entryYear = value),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Minat kegiatan', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final interest in AppConfig.interestOptions)
                  FilterChip(
                    label: Text(interest),
                    selected: _interests.contains(interest),
                    onSelected: (selected) => setState(() {
                      if (selected) {
                        _interests.add(interest);
                      } else {
                        _interests.remove(interest);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50), backgroundColor: kBrandBlue),
              child: _saving
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : const Text('Simpan perubahan'),
            ),
          ],
        ),
      ),
    );
  }
}
