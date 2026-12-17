import 'package:flutter/material.dart';

class GuideEntry {
  final String title;
  final String category;
  final String summary;
  final String body;
  final IconData icon;

  const GuideEntry({
    required this.title,
    required this.category,
    required this.summary,
    required this.body,
    required this.icon,
  });
}

class GuidesPage extends StatefulWidget {
  const GuidesPage({super.key});

  @override
  State<GuidesPage> createState() => _GuidesPageState();
}

class _GuidesPageState extends State<GuidesPage> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  static const List<GuideEntry> _guides = [
    GuideEntry(
      title: 'Mengenal lingkungan kampus',
      category: 'Adaptasi mahasiswa',
      summary: 'Kenali gedung, layanan, dan fasilitas penting di lingkungan kampus.',
      icon: Icons.apartment,
      body: 'Saat pertama kali menjadi mahasiswa, luangkan waktu untuk mengenali lokasi fakultas, ruang kelas, perpustakaan, laboratorium, tempat ibadah, pusat administrasi, dan layanan kemahasiswaan. Simpan kontak penting dan periksa pengumuman resmi kampus secara berkala. Informasi lokasi dan jam layanan dapat berubah, jadi konfirmasi kembali melalui kanal resmi kampus.',
    ),
    GuideEntry(
      title: 'Memahami KRS dan SIAKAD',
      category: 'Akademik',
      summary: 'Pahami fungsi Kartu Rencana Studi dan cara memeriksa jadwal kuliah.',
      icon: Icons.assignment,
      body: 'KRS berisi mata kuliah yang diambil mahasiswa pada semester berjalan. Periksa kode dan nama mata kuliah, jumlah SKS, dosen, hari, jam, kelas, serta ruang. Setelah KRS disetujui, simpan salinannya sebagai referensi. RuangKampus dapat membaca PDF KRS digital dan menampilkan hasilnya untuk diperiksa sebelum jadwal disimpan.',
    ),
    GuideEntry(
      title: 'Menggunakan LMS untuk perkuliahan',
      category: 'Akademik',
      summary: 'Kenali fungsi LMS untuk materi, aktivitas, dan pengumpulan tugas.',
      icon: Icons.laptop_chromebook,
      body: 'LMS biasanya digunakan dosen untuk membagikan materi, membuka aktivitas, memberi tugas, dan menerima pengumpulan. Periksa kelas yang tersedia, tanggal batas pengumpulan, format berkas, serta status submit setelah mengirim tugas. Jangan hanya mengandalkan notifikasi; cek kembali halaman tugas di LMS untuk memastikan pengumpulan berhasil.',
    ),
    GuideEntry(
      title: 'Mengatur tugas dan deadline',
      category: 'Produktivitas',
      summary: 'Catat tugas segera setelah diumumkan dan sisakan waktu untuk pemeriksaan.',
      icon: Icons.checklist,
      body: 'Masukkan nama tugas, mata kuliah, dan tenggat segera setelah dosen mengumumkannya. Saran tanggal otomatis di RuangKampus hanya membantu mengisi tanggal awal berdasarkan hari kuliah minggu berikutnya; tanggal tersebut bukan tenggat resmi. Selalu sesuaikan dengan instruksi dosen. Tandai tugas sebagai sudah dikumpulkan setelah benar-benar mengirimkannya.',
    ),
    GuideEntry(
      title: 'Memanfaatkan perpustakaan',
      category: 'Fasilitas kampus',
      summary: 'Gunakan sumber bacaan kampus untuk mendukung perkuliahan.',
      icon: Icons.local_library,
      body: 'Perpustakaan dapat menjadi tempat mencari buku, jurnal, dan referensi akademik. Cari tahu prosedur peminjaman, akses katalog, jam operasional, dan ketentuan penggunaan ruang belajar melalui informasi resmi perpustakaan kampus.',
    ),
    GuideEntry(
      title: 'Mengikuti organisasi dan kegiatan mahasiswa',
      category: 'Kemahasiswaan',
      summary: 'Temukan kegiatan yang sesuai minat dan jadwal perkuliahan.',
      icon: Icons.groups,
      body: 'Organisasi, komunitas, seminar, lomba, dan workshop dapat membantu mengembangkan kemampuan di luar kelas. Periksa penyelenggara, syarat peserta, biaya, lokasi, jadwal, serta batas pendaftaran. Pastikan informasi acara masih berlaku melalui tautan sumber atau kanal resmi penyelenggara.',
    ),
  ];

  List<GuideEntry> get _filteredGuides {
    final query = _query.toLowerCase().trim();
    if (query.isEmpty) return _guides;
    return _guides.where((guide) {
      return guide.title.toLowerCase().contains(query) ||
          guide.category.toLowerCase().contains(query) ||
          guide.summary.toLowerCase().contains(query);
    }).toList();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final guides = _filteredGuides;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Panduan Mahasiswa', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF315CCB), Color(0xFF7187E9)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Text(
              'Panduan sederhana untuk membantu menjalani kehidupan kampus.',
              style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold, height: 1.3),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _search,
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: 'Cari panduan...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                      icon: const Icon(Icons.close),
                    ),
            ),
          ),
          const SizedBox(height: 14),
          if (guides.isEmpty)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Text('Panduan tidak ditemukan.', textAlign: TextAlign.center),
            ),
          ...guides.map((guide) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(14),
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFFE9EFFF),
                      child: Icon(guide.icon, color: const Color(0xFF315CCB)),
                    ),
                    title: Text(guide.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text('${guide.category}\n${guide.summary}'),
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => GuideDetailPage(guide: guide)),
                    ),
                  ),
                ),
              )),
        ],
      ),
    );
  }
}

class GuideDetailPage extends StatelessWidget {
  final GuideEntry guide;
  const GuideDetailPage({super.key, required this.guide});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Panduan')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: const Color(0xFFE9EFFF),
            child: Icon(guide.icon, color: const Color(0xFF315CCB), size: 32),
          ),
          const SizedBox(height: 18),
          Text(guide.category, style: const TextStyle(color: Color(0xFF315CCB), fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(guide.title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 18),
          Text(guide.body, style: const TextStyle(fontSize: 15, height: 1.65)),
          const SizedBox(height: 24),
          const Text(
            'Catatan: panduan ini bersifat umum. Untuk prosedur, jadwal, dan ketentuan terbaru, ikuti informasi resmi kampus atau fakultas.',
            style: TextStyle(color: Colors.black54, fontSize: 12, height: 1.45),
          ),
        ],
      ),
    );
  }
}
