import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/event_item.dart';
import '../../services/event_parser.dart';
import '../../services/poster_ocr_service.dart';
import 'event_review_page.dart';
import 'event_widgets.dart';

enum _InputMode { none, poster, whatsapp }

/// Pintu masuk penambahan event: unggah poster (OCR), tempel teks WhatsApp, atau isi manual.
/// Tidak ada data yang diambil otomatis dari Instagram/media sosial atau dari pesan WhatsApp.
class EventInputPage extends StatefulWidget {
  const EventInputPage({super.key});

  @override
  State<EventInputPage> createState() => _EventInputPageState();
}

class _EventInputPageState extends State<EventInputPage> {
  _InputMode _mode = _InputMode.none;
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _textController = TextEditingController();

  String? _imagePath;
  bool _processing = false;
  bool _processedOnce = false;
  String? _error;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final file = await _picker.pickImage(source: source, maxWidth: 2200, maxHeight: 2200, imageQuality: 90);
      if (file == null) return;
      setState(() {
        _imagePath = file.path;
        _processedOnce = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Gambar belum dapat dibuka. Periksa izin akses lalu coba lagi.');
    }
  }

  Future<void> _processPoster() async {
    final path = _imagePath;
    if (path == null || _processing) return;
    setState(() {
      _processing = true;
      _error = null;
    });
    try {
      final result = await PosterOcrService.recognize(path);
      if (!mounted) return;
      if (result.lines.isEmpty) {
        setState(() {
          _processing = false;
          _processedOnce = true;
          _error = 'Tidak ada teks yang terbaca pada poster. Coba gambar yang lebih jelas, atau isi manual.';
        });
        return;
      }
      final parsed = EventParser.parseOcr(result.lines, rawText: result.text);
      setState(() {
        _processing = false;
        _processedOnce = true;
      });
      await _openReview(parsed, EventSource.poster);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _error = 'Poster belum dapat dibaca. Coba proses ulang, gunakan gambar lain, atau isi manual.';
      });
    }
  }

  Future<void> _processText() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    final parsed = EventParser.parseText(text);
    await _openReview(parsed, EventSource.whatsapp);
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (text.trim().isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Clipboard kosong. Salin teks informasi acara terlebih dahulu.')));
      return;
    }
    setState(() => _textController.text = text);
  }

  Future<void> _openReview(ParsedEvent parsed, EventSource source) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => EventReviewPage(parsed: parsed, source: source, posterPath: source == EventSource.poster ? _imagePath : null)),
    );
    if (saved == true && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah event', style: TextStyle(fontWeight: FontWeight.bold))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          const Text(
            'Ubah poster atau informasi dari grup menjadi event yang rapi. Hasil pembacaan selalu kamu periksa dulu sebelum disimpan.',
            style: TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 14),
          _ModeButton(
            icon: Icons.image_outlined,
            title: 'Unggah Poster',
            subtitle: 'Pilih dari galeri atau ambil foto, lalu baca otomatis dengan OCR.',
            selected: _mode == _InputMode.poster,
            onTap: () => setState(() => _mode = _InputMode.poster),
          ),
          _ModeButton(
            icon: Icons.chat_outlined,
            title: 'Tempel Teks WhatsApp',
            subtitle: 'Salin pesan informasi acara, lalu tempel di sini.',
            selected: _mode == _InputMode.whatsapp,
            onTap: () => setState(() => _mode = _InputMode.whatsapp),
          ),
          _ModeButton(
            icon: Icons.edit_note,
            title: 'Isi Manual',
            subtitle: 'Isi semua informasi sendiri tanpa poster atau teks.',
            selected: false,
            onTap: () => _openReview(ParsedEvent(), EventSource.manual),
          ),
          const SizedBox(height: 8),
          if (_mode == _InputMode.poster) _buildPosterSection(),
          if (_mode == _InputMode.whatsapp) _buildTextSection(),
        ],
      ),
    );
  }

  Widget _buildPosterSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: _processing ? null : () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Pilih dari galeri'),
                ),
                OutlinedButton.icon(
                  onPressed: _processing ? null : () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Ambil foto'),
                ),
              ],
            ),
            if (_imagePath != null) ...[
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: Image.file(File(_imagePath!), fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Padding(padding: EdgeInsets.all(24), child: Text('Pratinjau tidak dapat ditampilkan.'))),
                ),
              ),
              const SizedBox(height: 6),
              const Text('Pratinjau poster', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: Colors.black45)),
              const SizedBox(height: 12),
              if (_processing)
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5)),
                    SizedBox(width: 12),
                    Text('Membaca teks poster...'),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _processPoster,
                        icon: const Icon(Icons.document_scanner_outlined),
                        label: Text(_processedOnce ? 'Baca lagi' : 'Baca Informasi'),
                      ),
                    ),
                    if (_processedOnce) ...[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(onPressed: _processPoster, icon: const Icon(Icons.refresh), label: const Text('Proses ulang')),
                    ],
                  ],
                ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFFFF1F2), borderRadius: BorderRadius.circular(12)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.error_outline, color: Color(0xFFB83243), size: 20),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_error!, style: const TextStyle(color: Color(0xFFB83243), fontSize: 13))),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => _openReview(ParsedEvent(), EventSource.manual),
                child: const Text('Isi manual saja'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTextSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _textController,
              minLines: 7,
              maxLines: 16,
              keyboardType: TextInputType.multiline,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Teks informasi acara',
                hintText: 'Tempel pesan WhatsApp di sini...',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _textController.text.trim().isEmpty ? null : _processText,
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: const Text('Baca Informasi'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(onPressed: _pasteFromClipboard, icon: const Icon(Icons.content_paste), label: const Text('Tempel')),
              ],
            ),
            if (_textController.text.isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: () => setState(_textController.clear), child: const Text('Kosongkan teks')),
              ),
          ],
        ),
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _ModeButton({required this.icon, required this.title, required this.subtitle, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: selected ? kEventColor : Colors.transparent, width: 1.6),
      ),
      child: ListTile(
        leading: CircleAvatar(backgroundColor: kEventColor.withValues(alpha: 0.12), child: Icon(icon, color: kEventColor)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12.5)),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
