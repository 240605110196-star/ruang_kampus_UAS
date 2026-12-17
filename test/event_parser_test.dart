import 'package:flutter_test/flutter_test.dart';
import 'package:ruang_kampus/models/event_item.dart';
import 'package:ruang_kampus/services/event_parser.dart';

String? key(DateTime? d) => d == null ? null : dateKey(d);

void main() {
  test('teks WhatsApp offline: judul, tanggal, jam, lokasi, deadline dipisah dengan benar', () {
    final e = EventParser.parseText('''
📢 *SEMINAR NASIONAL TEKNOLOGI INFORMASI 2027*
Tema: "Peran Kecerdasan Buatan dalam Pendidikan Tinggi"

📅 Hari/Tanggal : Sabtu, 20 Februari 2027
⏰ Waktu : 08.00 - 12.00 WIB
📍 Tempat : Auditorium Gedung Pascasarjana UIN Malang
🗓 Pendaftaran: 1 - 15 Februari 2027
📝 Daftar: https://forms.gle/AbC123xyz
Diselenggarakan oleh: HMJ Teknik Informatika UIN Malang
''');
    expect(e.title, 'SEMINAR NASIONAL TEKNOLOGI INFORMASI 2027');
    expect(e.category, EventCategory.seminar);
    expect(key(e.date), '2027-02-20');
    expect(key(e.registrationDeadline), '2027-02-15'); // deadline bukan tanggal acara
    expect(e.startTime, '08:00');
    expect(e.endTime, '12:00');
    expect(e.mode, EventMode.offline);
    expect(e.location, 'Auditorium Gedung Pascasarjana UIN Malang');
    expect(e.registrationLink, 'https://forms.gle/AbC123xyz');
    expect(e.organizer, 'HMJ Teknik Informatika UIN Malang');
  });

  test('event online: lokasi fisik dikosongkan dan platform terdeteksi', () {
    final e = EventParser.parseText('''
WEBINAR "Karir di Era Digital"
Minggu, 7 Maret 2027
Pukul 19.00 WIB
Via Zoom Meeting
Link Zoom: https://us02web.zoom.us/j/123456789
Pendaftaran maksimal 5 Maret 2027 pukul 23.59 WIB
''');
    expect(e.mode, EventMode.online);
    expect(e.location, isNull);
    expect(e.onlinePlatform, 'Zoom');
    expect(key(e.date), '2027-03-07');
    expect(e.startTime, '19:00'); // 23.59 adalah jam deadline, bukan jam acara
    expect(key(e.registrationDeadline), '2027-03-05');
  });

  test('tahun tidak ada: tanggal tidak dikarang', () {
    final e = EventParser.parseText('Workshop UI/UX Design\nTanggal: 12 Januari\nTempat: Lab Multimedia Gedung B');
    expect(e.date, isNull);
    expect(e.dateHint, isNotNull);
  });

  test('hanya tanggal pendaftaran/pengumuman: tanggal acara dikosongkan', () {
    final e = EventParser.parseText('Beasiswa Unggulan 2027\nPendaftaran dibuka 1 Januari 2027 s/d 28 Februari 2027\nPengumuman: 15 Maret 2027');
    expect(e.date, isNull);
    expect(key(e.registrationDeadline), '2027-02-28');
  });

  test('harga bukan jam, dan jam tanpa label tetap terbaca', () {
    final e = EventParser.parseText('Pelatihan Public Speaking\nHTM Rp 25.000\nJumat, 4 Juni 2027 jam 13.30 WIB\nRuang Seminar Lt 3');
    expect(e.startTime, '13:30');
    expect(key(e.date), '2027-06-04');
  });

  test('poster OCR: judul dipilih dari teks terbesar dan digabung antar baris', () {
    final e = EventParser.parseOcr([
      const OcrLine(text: 'UNIVERSITAS ISLAM NEGERI', top: 30, height: 18),
      const OcrLine(text: 'MAULANA MALIK IBRAHIM MALANG', top: 52, height: 18),
      const OcrLine(text: 'NATIONAL', top: 200, height: 70),
      const OcrLine(text: 'WORKSHOP', top: 275, height: 72),
      const OcrLine(text: 'ON ARTIFICIAL INTELLIGENCE', top: 350, height: 40),
      const OcrLine(text: 'Join us and be part of it!', top: 410, height: 24),
      const OcrLine(text: 'Senin, 12 Januari 2027', top: 600, height: 28),
      const OcrLine(text: '08.00 - 15.30 WIB', top: 635, height: 28),
      const OcrLine(text: 'Lokasi: Aula Gedung Sains dan Teknologi', top: 670, height: 26),
      const OcrLine(text: 'Pendaftaran s.d. 5 Januari 2027', top: 710, height: 22),
    ]);
    expect(e.title, contains('WORKSHOP'));
    expect(e.title, isNot(contains('UNIVERSITAS')));
    expect(e.category, EventCategory.workshop);
    expect(key(e.date), '2027-01-12');
    expect(e.startTime, '08:00');
    expect(e.endTime, '15:30');
    expect(key(e.registrationDeadline), '2027-01-05');
  });

  test('teks kosong tidak menghasilkan data palsu', () {
    final e = EventParser.parseText('halo   \n\n ok');
    expect(e.date, isNull);
    expect(e.startTime, isNull);
    expect(e.location, isNull);
  });
}
