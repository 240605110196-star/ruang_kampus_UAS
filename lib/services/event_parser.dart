import '../models/event_item.dart';

/// Satu baris teks hasil OCR beserta posisinya pada gambar.
class OcrLine {
  final String text;
  final double left;
  final double top;
  final double width;
  final double height;

  const OcrLine({
    required this.text,
    this.left = 0,
    this.top = 0,
    this.width = 0,
    this.height = 0,
  });

  double get bottom => top + height;
}

/// Hasil pembacaan informasi event. Semua field boleh kosong; pengguna
/// akan memeriksa dan melengkapinya di halaman review. Tidak ada data yang dikarang.
class ParsedEvent {
  String? title;
  EventCategory? category;
  DateTime? date;

  /// Petunjuk tanggal yang tidak bisa dipastikan (mis. "12 Januari" tanpa tahun).
  String? dateHint;
  String? startTime;
  String? endTime;
  EventMode? mode;
  String? location;
  String? onlinePlatform;
  String? registrationLink;
  String? meetingLink;
  String? organizer;
  String? description;
  DateTime? registrationDeadline;
  final List<String> notes = [];
  String rawText = '';

  bool get hasAnything =>
      (title ?? '').isNotEmpty ||
      date != null ||
      (location ?? '').isNotEmpty ||
      (startTime ?? '').isNotEmpty ||
      (registrationLink ?? '').isNotEmpty ||
      (meetingLink ?? '').isNotEmpty ||
      (organizer ?? '').isNotEmpty;
}

enum _DateRole { event, registration, other, unlabeled }

class _DateMatch {
  final int line;
  final int start;
  final int end;
  final DateTime? first;
  final DateTime? last;
  final String hint;
  _DateRole role = _DateRole.unlabeled;

  _DateMatch(this.line, this.start, this.end, this.first, this.last, this.hint);

  bool get resolved => first != null;
}

class _TimeMatch {
  final int line;
  final String start;
  final String? end;
  _TimeMatch(this.line, this.start, this.end);
}

class _Link {
  final int line;
  final String url;
  _Link(this.line, this.url);
}

/// Pembaca informasi event berbasis aturan (heuristik) untuk bahasa Indonesia.
class EventParser {
  EventParser._();

  // ---------------------------------------------------------------- API

  /// Untuk teks yang ditempel (mis. dari WhatsApp). Tanpa informasi posisi.
  static ParsedEvent parseText(String text) {
    final lines = <OcrLine>[
      for (final raw in text.split(RegExp(r'\r?\n'))) OcrLine(text: raw),
    ];
    return _parse(lines, rawText: text, hasGeometry: false);
  }

  /// Untuk hasil OCR poster, lengkap dengan posisi dan tinggi tiap baris.
  static ParsedEvent parseOcr(List<OcrLine> lines, {String? rawText}) {
    final sorted = [...lines]..sort((a, b) {
        final byTop = a.top.compareTo(b.top);
        return byTop != 0 ? byTop : a.left.compareTo(b.left);
      });
    return _parse(
      sorted,
      rawText: rawText ?? sorted.map((line) => line.text).join('\n'),
      hasGeometry: true,
    );
  }

  // ---------------------------------------------------------- Konstanta

  static const _monthNames = <String, int>{
    'januari': 1, 'january': 1, 'jan': 1,
    'februari': 2, 'pebruari': 2, 'february': 2, 'feb': 2,
    'maret': 3, 'march': 3, 'mar': 3,
    'april': 4, 'apr': 4,
    'mei': 5, 'may': 5,
    'juni': 6, 'june': 6, 'jun': 6,
    'juli': 7, 'july': 7, 'jul': 7,
    'agustus': 8, 'august': 8, 'agu': 8, 'agt': 8, 'ags': 8, 'aug': 8,
    'september': 9, 'sept': 9, 'sep': 9,
    'oktober': 10, 'october': 10, 'okt': 10, 'oct': 10,
    'november': 11, 'nopember': 11, 'nov': 11, 'nop': 11,
    'desember': 12, 'december': 12, 'des': 12, 'dec': 12,
  };

  static final String _monthPattern = (() {
    final names = _monthNames.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
    return '(?<![A-Za-z])(?:${names.join('|')})(?![A-Za-z])\\.?';
  })();

  static const _rangeSep = r'(?:-|s/d|s\.d\.?|sd|sampai|hingga|to|&|dan)';

  static final RegExp _crossMonthRange = RegExp(
    r'(?<!\d)(\d{1,2})\s*(' + _monthPattern + r')\s*' + _rangeSep + r'\s*(\d{1,2})\s*(' + _monthPattern + r')\s*,?\s*(\d{4})?(?!\d)',
    caseSensitive: false,
  );
  static final RegExp _sameMonthRange = RegExp(
    r'(?<![\d.:/])(\d{1,2})\s*' + _rangeSep + r'\s*(\d{1,2})\s*(' + _monthPattern + r')\s*,?\s*(\d{4})?(?!\d)',
    caseSensitive: false,
  );
  static final RegExp _singleDate = RegExp(
    r'(?<![\d.:/])(\d{1,2})(?:st|nd|rd|th)?\s*(' + _monthPattern + r')\s*,?\s*(\d{4})?(?!\d)',
    caseSensitive: false,
  );
  static final RegExp _monthFirstDate = RegExp(
    '(' + _monthPattern + r')\s*(\d{1,2})(?:st|nd|rd|th)?\s*,?\s*(\d{4})(?!\d)',
    caseSensitive: false,
  );
  static final RegExp _numericDate = RegExp(r'(?<![\d.:/])(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4}|\d{2})(?!\d)');

  static final RegExp _timeToken = RegExp(r'(?<![\d.:/])(\d{1,2})[.:](\d{2})(?!\d|[.:/]\d)');

  static final RegExp _url = RegExp(
    r'(?:https?://|www\.)[^\s<>"]+|(?<![@\w.])(?:bit\.ly|s\.id|forms\.gle|linktr\.ee|tinyurl\.com|zoom\.us|meet\.google\.com|youtu\.be|teams\.microsoft\.com)/[^\s<>"]+',
    caseSensitive: false,
  );

  static const _registrationWords = [
    'pendaftaran', 'registrasi', 'daftar', 'registration', 'register', 'deadline', 'batas', 'closing',
    'close', 'early bird', 'earlybird', 'open registration', 'open reg', 'last day',
  ];
  static const _otherDateWords = [
    'pengumpulan', 'pengiriman', 'abstrak', 'abstract', 'naskah', 'full paper', 'karya', 'submission',
    'submit', 'pengumuman', 'announcement', 'pembayaran', 'payment', 'bayar', 'seleksi', 'technical meeting',
    'penjurian', 'babak penyisihan',
  ];
  static const _eventDateWords = [
    'pelaksanaan', 'hari/tanggal', 'hari, tanggal', 'hari / tanggal', 'tanggal acara', 'hari tanggal', 'waktu',
    'when', 'date', 'hari h', 'event day', 'puncak acara', 'acara', 'tanggal',
  ];

  static const _titleKeywords = [
    'seminar', 'workshop', 'webinar', 'lomba', 'kompetisi', 'competition', 'contest', 'conference', 'konferensi',
    'pelatihan', 'training', 'beasiswa', 'scholarship', 'festival', 'talkshow', 'talk show', 'expo', 'summit',
    'forum', 'olimpiade', 'hackathon', 'bootcamp', 'masterclass', 'kuliah umum', 'studium generale', 'pertukaran',
    'exchange', 'open recruitment', 'oprec', 'pkkmb', 'pameran', 'simposium', 'symposium', 'championship',
    'call for paper', 'lecture', 'sharing session', 'class', 'diklat', 'bimtek', 'lokakarya', 'cup',
  ];

  static const _titlePenaltyWords = [
    'presented by', 'diselenggarakan', 'dipersembahkan', 'bekerja sama', 'bekerjasama', 'in collaboration',
    'media partner', 'sponsored', 'sponsor', 'supported by', 'didukung', 'official', 'kampus merdeka',
    'universitas', 'institut', 'politeknik', 'himpunan', 'fakultas', 'program studi', 'dema ',
    'hubungi', 'contact', 'narahubung', 'informasi lebih lanjut', 'more info', 'follow', 'instagram',
    'pendaftaran', 'registrasi', 'registration', 'biaya', 'htm', 'free', 'gratis', 'benefit', 'fasilitas',
    'syarat', 'ketentuan', 'sertifikat', 'certificate', 'pembicara', 'speaker', 'narasumber', 'moderator',
    'keynote', 'guest star', 'link', 'scan', 'barcode', 'qr', 'tempat', 'lokasi', 'venue', 'alamat',
    'tanggal', 'waktu', 'hari/', 'pukul', 'jam ',
  ];

  static const _ctaWords = [
    'join us', "let's join", 'lets join', 'ayo', 'segera daftar', 'jangan lewatkan', "don't miss", 'dont miss',
    'be part of', 'terbuka untuk umum', 'open for public', 'yuk', 'daftarkan', 'bergabunglah', 'kuota terbatas',
    'limited seat', 'pastikan', 'catat tanggalnya', 'save the date', 'coming soon', 'info lengkap',
    'halo', 'hallo', 'hai ', 'assalamu', 'salam', 'selamat pagi', 'selamat siang', 'selamat sore', 'selamat malam',
    'dear', 'permisi', 'bismillah', 'shalom',
  ];

  static const _organizerLabel =
      r'^(diselenggarakan oleh|dipersembahkan oleh|diselenggarakan|penyelenggara|organized by|organised by|presented by|hosted by|oleh)\s*[:\-]\s*(.*)$';
  static const _organizerLabelNoColon =
      r'^(diselenggarakan oleh|dipersembahkan oleh|penyelenggara|organized by|organised by|presented by|hosted by)\s+(.+)$';
  static const _organizerStart =
      r'^(hima|hmj|hmp|bem|dema|ukm|ukkm|himpunan mahasiswa|himpunan|fakultas|program studi|prodi|pusat studi|pusat|lembaga|unit kegiatan mahasiswa|dewan eksekutif|senat|komunitas|community|ormawa)\b';

  static const _platformPatterns = <String, String>{
    'Zoom': r'zoom',
    'Google Meet': r'google\s*meet|gmeet|g-meet|meet\.google',
    'Microsoft Teams': r'microsoft\s*teams|ms\s*teams|teams\.microsoft|teams\.live',
    'Webex': r'webex',
    'YouTube': r'youtube|youtu\.be',
  };

  static final RegExp _onlineSignal = RegExp(
    r'zoom|google\s*meet|gmeet|g-meet|meet\.google|microsoft\s*teams|ms\s*teams|webex|youtube|live\s*streaming|streaming|webinar|secara\s+(?:online|daring|virtual)|via\s+(?:online|daring)|\(online\)|\bdaring\b|\bvirtual\b|\bonline\b',
    caseSensitive: false,
  );
  static final RegExp _offlineSignal = RegExp(r'\boffline\b|\bluring\b|\btatap muka\b|\bonsite\b|\bon-site\b', caseSensitive: false);
  static final RegExp _hybridSignal = RegExp(r'\bhybrid\b|offline\s*(?:&|dan|and|\+)\s*online|online\s*(?:&|dan|and|\+)\s*offline', caseSensitive: false);

  static final RegExp _locationLabel = RegExp(
    r'^(tempat|lokasi|venue|place|location|alamat|where|lokasi acara|tempat pelaksanaan)\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  );
  static final RegExp _venueStart = RegExp(
    r'^(aula|auditorium|gedung|ruang|ruangan|hall|ballroom|lantai|lt\.|laboratorium|lab\.?|graha|convention|masjid|perpustakaan)\b',
    caseSensitive: false,
  );

  // --------------------------------------------------------- Implementasi

  static ParsedEvent _parse(List<OcrLine> source, {required String rawText, required bool hasGeometry}) {
    final result = ParsedEvent()..rawText = rawText;

    // Bersihkan baris dan simpan peta ke baris asli (untuk geometri).
    final lines = <OcrLine>[];
    for (final item in source) {
      final cleaned = _clean(item.text);
      if (cleaned.isEmpty) continue;
      lines.add(OcrLine(text: cleaned, left: item.left, top: item.top, width: item.width, height: item.height));
    }
    if (lines.isEmpty) {
      result.notes.add('Tidak ada teks yang terbaca.');
      return result;
    }
    final texts = lines.map((line) => line.text).toList();

    // ---- Tanggal ----
    final dates = <_DateMatch>[];
    for (var i = 0; i < texts.length; i++) {
      dates.addAll(_findDates(texts[i], i));
    }
    for (final match in dates) {
      match.role = _roleFor(texts, match.line, match.start, match.end);
    }
    _chooseDates(result, dates);

    // ---- Jam ----
    final times = _findTimes(texts);
    final eventDateLine = _eventDateLine(dates, result.date);
    if (times.isNotEmpty) {
      times.sort((a, b) {
        final da = eventDateLine == null ? a.line : (a.line - eventDateLine).abs();
        final db = eventDateLine == null ? b.line : (b.line - eventDateLine).abs();
        return da != db ? da.compareTo(db) : a.line.compareTo(b.line);
      });
      final best = times.first;
      result.startTime = best.start;
      result.endTime = best.end;
    }
    if (result.startTime == null) {
      result.notes.add('Jam acara belum terdeteksi. Isi manual jika diperlukan (opsional).');
    }

    // ---- Link ----
    _findLinks(texts, result);

    // ---- Lokasi dan jenis pelaksanaan ----
    _findLocationAndMode(texts, result);

    // ---- Judul ----
    final titleIndexes = _chooseTitle(lines, dates, hasGeometry);
    if (titleIndexes.isNotEmpty) {
      result.title = _tidyTitle(titleIndexes.map((index) => texts[index]).join(' '));
    }

    // ---- Penyelenggara ----
    result.organizer = _findOrganizer(texts, titleIndexes.toSet());

    // ---- Deskripsi singkat (hanya bila ada label Tema) ----
    for (var i = 0; i < texts.length; i++) {
      final match = RegExp(r'^(tema|theme)\s*[:\-]\s*(.+)$', caseSensitive: false).firstMatch(texts[i]);
      if (match != null) {
        result.description = _stripQuotes(match.group(2)!.trim());
        break;
      }
    }
    if ((result.title ?? '').isEmpty && (result.description ?? '').isNotEmpty) {
      result.title = result.description;
      result.description = null;
    }

    // ---- Kategori ----
    result.category = _detectCategory(result.title ?? '', texts.join('\n'));

    if ((result.title ?? '').isEmpty) {
      result.notes.add('Judul acara belum terdeteksi. Isi atau perbaiki secara manual.');
    }
    if (result.category == null) {
      result.notes.add('Kategori belum dapat ditentukan. Pilih kategori yang sesuai.');
    }
    if (result.mode == null) {
      result.notes.add('Jenis pelaksanaan (offline/online/hybrid) belum jelas. Pilih secara manual.');
    }
    return result;
  }

  // ------------------------------------------------------------ Pembersihan

  static final RegExp _emoji = RegExp(
    r'[\u{1F000}-\u{1FAFF}\u{2190}-\u{21FF}\u{2300}-\u{23FF}\u{2460}-\u{24FF}\u{25A0}-\u{27BF}\u{2B00}-\u{2BFF}\u{FE0F}\u{200D}\u{200B}\u{00A0}]',
    unicode: true,
  );

  static String _clean(String value) {
    var text = value.replaceAll(_emoji, ' ');
    text = text.replaceAll(RegExp(r'[*_~`]'), '');
    text = text.replaceAll(RegExp('[\u2013\u2014\u2212]'), '-');
    text = text.replaceAll(RegExp('[\u201C\u201D]'), '"').replaceAll(RegExp('[\u2018\u2019]'), "'");
    text = text.replaceAll(RegExp(r'^[\s\-•·▪►▶>|]+'), '');
    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return text;
  }

  static String _stripQuotes(String value) {
    var text = value.trim();
    while (text.length >= 2 && (text.startsWith('"') || text.startsWith("'")) && text[text.length - 1] == text[0]) {
      text = text.substring(1, text.length - 1).trim();
    }
    // Tanda kutip yang tidak berpasangan dibuang agar judul tidak terlihat rusak.
    if ('"'.allMatches(text).length.isOdd) text = text.replaceAll('"', '');
    return text.trim();
  }

  static String _tidyTitle(String value) {
    var text = _stripQuotes(value).replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.length > 140) text = '${text.substring(0, 140).trim()}...';
    return text;
  }

  // ------------------------------------------------------------------ Tanggal

  static List<_DateMatch> _findDates(String line, int index) {
    final found = <_DateMatch>[];
    bool overlaps(int start, int end) => found.any((m) => start < m.end && end > m.start);

    DateTime? make(int? year, int month, int day) {
      if (year == null || year < 2000 || year > 2100) return null;
      if (month < 1 || month > 12 || day < 1 || day > 31) return null;
      final date = DateTime(year, month, day);
      if (date.month != month || date.day != day) return null;
      return date;
    }

    int monthOf(String name) => _monthNames[name.toLowerCase().replaceAll('.', '')] ?? 0;
    String monthLabel(int month) => const [
          '', 'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
        ][month];

    for (final m in _crossMonthRange.allMatches(line)) {
      if (overlaps(m.start, m.end)) continue;
      final d1 = int.parse(m.group(1)!);
      final m1 = monthOf(m.group(2)!);
      final d2 = int.parse(m.group(3)!);
      final m2 = monthOf(m.group(4)!);
      final year = m.group(5) == null ? null : int.parse(m.group(5)!);
      found.add(_DateMatch(index, m.start, m.end, make(year, m1, d1), make(year, m2, d2), '$d1 ${monthLabel(m1)} - $d2 ${monthLabel(m2)}'));
    }
    for (final m in _sameMonthRange.allMatches(line)) {
      if (overlaps(m.start, m.end)) continue;
      final d1 = int.parse(m.group(1)!);
      final d2 = int.parse(m.group(2)!);
      final mo = monthOf(m.group(3)!);
      final year = m.group(4) == null ? null : int.parse(m.group(4)!);
      found.add(_DateMatch(index, m.start, m.end, make(year, mo, d1), make(year, mo, d2), '$d1-$d2 ${monthLabel(mo)}'));
    }
    for (final m in _singleDate.allMatches(line)) {
      if (overlaps(m.start, m.end)) continue;
      final d = int.parse(m.group(1)!);
      final mo = monthOf(m.group(2)!);
      final year = m.group(3) == null ? null : int.parse(m.group(3)!);
      final date = make(year, mo, d);
      found.add(_DateMatch(index, m.start, m.end, date, date, '$d ${monthLabel(mo)}'));
    }
    for (final m in _monthFirstDate.allMatches(line)) {
      if (overlaps(m.start, m.end)) continue;
      final mo = monthOf(m.group(1)!);
      final d = int.parse(m.group(2)!);
      final year = int.parse(m.group(3)!);
      final date = make(year, mo, d);
      found.add(_DateMatch(index, m.start, m.end, date, date, '$d ${monthLabel(mo)} $year'));
    }
    for (final m in _numericDate.allMatches(line)) {
      if (overlaps(m.start, m.end)) continue;
      final d = int.parse(m.group(1)!);
      final mo = int.parse(m.group(2)!);
      var year = int.parse(m.group(3)!);
      if (m.group(3)!.length == 2) year += 2000;
      final date = make(year, mo, d);
      if (date == null) continue;
      found.add(_DateMatch(index, m.start, m.end, date, date, dateKey(date)));
    }
    found.sort((a, b) => a.start.compareTo(b.start));
    return found;
  }

  static bool _hasAny(String text, List<String> words) {
    final lower = text.toLowerCase();
    return words.any(lower.contains);
  }

  static _DateRole _roleFor(List<String> texts, int line, int start, int end) {
    final text = texts[line];
    final prefixStart = start - 45 < 0 ? 0 : start - 45;
    final prefix = text.substring(prefixStart, start);
    final suffixEnd = end + 32 > text.length ? text.length : end + 32;
    final suffix = text.substring(end, suffixEnd);

    _DateRole classify(String chunk) {
      if (_hasAny(chunk, _otherDateWords)) return _DateRole.other;
      if (_hasAny(chunk, _registrationWords)) return _DateRole.registration;
      if (_hasAny(chunk, _eventDateWords)) return _DateRole.event;
      return _DateRole.unlabeled;
    }

    var role = classify(prefix);
    if (role == _DateRole.unlabeled) role = classify(suffix);
    // Baris yang hanya berisi tanggal: lihat label pada baris sebelumnya.
    if (role == _DateRole.unlabeled && line > 0) {
      final onlyDate = prefix.replaceAll(RegExp(r'[A-Za-z]+,?\s*'), '').trim().isEmpty;
      if (onlyDate) {
        final previous = texts[line - 1];
        if (previous.length <= 60) role = classify(previous);
      }
    }
    return role;
  }

  static void _chooseDates(ParsedEvent result, List<_DateMatch> dates) {
    if (dates.isEmpty) {
      result.notes.add('Tanggal acara belum ditemukan. Pilih tanggal secara manual.');
      return;
    }
    final registration = dates.where((d) => d.role == _DateRole.registration && d.resolved).toList();
    if (registration.isNotEmpty) {
      DateTime latest = registration.first.last ?? registration.first.first!;
      for (final match in registration) {
        final end = match.last ?? match.first!;
        if (end.isAfter(latest)) latest = end;
      }
      result.registrationDeadline = latest;
    }

    final eventLabeled = dates.where((d) => d.role == _DateRole.event).toList();
    final unlabeled = dates.where((d) => d.role == _DateRole.unlabeled).toList();

    DateTime? chosen;
    String? hint;
    if (eventLabeled.isNotEmpty) {
      final resolved = eventLabeled.where((d) => d.resolved).toList();
      if (resolved.isNotEmpty) {
        chosen = resolved.first.first;
      } else {
        hint = eventLabeled.first.hint;
      }
    } else if (unlabeled.isNotEmpty) {
      final resolved = unlabeled.where((d) => d.resolved).toList();
      final unique = {for (final d in resolved) dateKey(d.first!): d.first!};
      if (unique.length == 1) {
        chosen = unique.values.first;
      } else if (unique.length > 1) {
        hint = 'Beberapa tanggal ditemukan: ${resolved.map((d) => d.hint).join('; ')}';
      } else {
        hint = unlabeled.first.hint;
      }
    }

    if (chosen != null) {
      result.date = chosen;
      return;
    }
    if (hint != null) {
      final onlyYearMissing = !hint.startsWith('Beberapa');
      result.dateHint = hint;
      result.notes.add(onlyYearMissing
          ? 'Tanggal "$hint" ditemukan tetapi tahunnya tidak jelas. Pilih tanggal acara secara manual.'
          : 'Tanggal acara tidak dapat dipastikan. $hint. Pilih tanggal acara secara manual.');
    } else {
      result.notes.add('Hanya tanggal pendaftaran/pengumuman/pembayaran yang terbaca, bukan tanggal pelaksanaan. Pilih tanggal acara secara manual.');
    }
  }

  static int? _eventDateLine(List<_DateMatch> dates, DateTime? chosen) {
    if (chosen == null) return null;
    for (final match in dates) {
      if (match.first != null && dateKey(match.first!) == dateKey(chosen)) return match.line;
    }
    return null;
  }

  // -------------------------------------------------------------------- Jam

  static List<_TimeMatch> _findTimes(List<String> texts) {
    final result = <_TimeMatch>[];
    for (var i = 0; i < texts.length; i++) {
      final line = texts[i];
      final tokens = _timeToken.allMatches(line).toList();
      for (var t = 0; t < tokens.length; t++) {
        final token = tokens[t];
        final hour = int.parse(token.group(1)!);
        final minute = int.parse(token.group(2)!);
        if (hour > 23 || minute > 59) continue;
        final before = line.substring(0, token.start).toLowerCase();
        if (RegExp(r'rp\.?\s*$').hasMatch(before)) continue;
        final contextStart = token.start - 40 < 0 ? 0 : token.start - 40;
        final context = line.substring(contextStart, token.start);
        final contextAfter = line.substring(token.end, token.end + 30 > line.length ? line.length : token.end + 30);
        if (_hasAny(context, _registrationWords) || _hasAny(context, _otherDateWords)) continue;
        if (_hasAny(contextAfter, ['deadline', 'batas akhir', 'closing'])) continue;

        // Jam selesai: token berikutnya di baris yang sama setelah pemisah rentang.
        String? end;
        final tail = line.substring(token.end);
        final range = RegExp(r'^\s*(?:WIB|WITA|WIT)?\s*(?:-|s/d|sd|sampai|hingga|to)\s*(?:(\d{1,2})[.:](\d{2})|selesai|finish|end|dst)', caseSensitive: false).firstMatch(tail);
        if (range != null && range.group(1) != null) {
          final eh = int.parse(range.group(1)!);
          final em = int.parse(range.group(2)!);
          if (eh <= 23 && em <= 59) end = formatHm(eh, em);
          t++; // lewati token jam selesai
        }
        result.add(_TimeMatch(i, formatHm(hour, minute), end));
        break; // satu jam per baris sudah cukup
      }
    }
    return result;
  }

  // ------------------------------------------------------------------- Link

  static void _findLinks(List<String> texts, ParsedEvent result) {
    final links = <_Link>[];
    for (var i = 0; i < texts.length; i++) {
      for (final match in _url.allMatches(texts[i])) {
        var url = match.group(0)!.replaceAll(RegExp(r'[.,;:)\]]+$'), '');
        if (url.isEmpty) continue;
        if (!url.toLowerCase().startsWith('http')) url = 'https://$url';
        links.add(_Link(i, url));
      }
    }
    final meetingHost = RegExp(r'zoom\.us|meet\.google\.com|teams\.microsoft\.com|teams\.live\.com|webex\.com|youtube\.com|youtu\.be|whereby\.com', caseSensitive: false);
    final ignoredHost = RegExp(r'instagram\.com|wa\.me|t\.me|api\.whatsapp\.com|tiktok\.com|facebook\.com|twitter\.com|x\.com', caseSensitive: false);
    final formHost = RegExp(r'forms\.gle|docs\.google\.com/forms|bit\.ly|s\.id|linktr\.ee|tinyurl\.com|forms\.office\.com|typeform\.com', caseSensitive: false);

    for (final link in links) {
      if (ignoredHost.hasMatch(link.url)) continue;
      if (meetingHost.hasMatch(link.url)) {
        result.meetingLink ??= link.url;
        continue;
      }
      final context = '${link.line > 0 ? texts[link.line - 1] : ''} ${texts[link.line]}';
      if (formHost.hasMatch(link.url) || _hasAny(context, _registrationWords)) {
        result.registrationLink ??= link.url;
      }
    }
    final platform = result.meetingLink;
    if (platform != null) {
      for (final entry in _platformPatterns.entries) {
        if (RegExp(entry.value, caseSensitive: false).hasMatch(platform)) {
          result.onlinePlatform = entry.key;
          break;
        }
      }
    }
  }

  // ----------------------------------------------------- Lokasi dan jenis

  static void _findLocationAndMode(List<String> texts, ParsedEvent result) {
    String? physical;
    var onlineSignal = false;
    var offlineSignal = false;
    var hybridSignal = false;
    String? platform = result.onlinePlatform;

    for (var i = 0; i < texts.length; i++) {
      final line = texts[i];
      final lower = line.toLowerCase();
      final isRegistrationLine = _hasAny(lower, _registrationWords);

      if (_hybridSignal.hasMatch(line)) hybridSignal = true;
      if (_offlineSignal.hasMatch(line)) offlineSignal = true;

      final label = _locationLabel.firstMatch(line);
      if (label != null) {
        var value = (label.group(2) ?? '').trim();
        if (value.isEmpty && i + 1 < texts.length) value = texts[i + 1];
        if (value.isNotEmpty) {
          if (_onlineSignal.hasMatch(value)) {
            onlineSignal = true;
            platform ??= _platformFrom(value);
          } else if (physical == null) {
            physical = value;
          }
        }
        continue;
      }

      if (!isRegistrationLine && _onlineSignal.hasMatch(line)) {
        onlineSignal = true;
        platform ??= _platformFrom(line);
      }
      if (physical == null && _venueStart.hasMatch(line) && !_onlineSignal.hasMatch(line) && line.length <= 90) {
        physical = line;
      }
    }

    if (result.meetingLink != null) onlineSignal = true;
    if (platform != null) result.onlinePlatform = platform;

    if (hybridSignal || (onlineSignal && physical != null)) {
      result.mode = EventMode.hybrid;
      result.location = physical;
      if (physical == null) result.notes.add('Acara hybrid terdeteksi, tetapi lokasi fisik belum ditemukan. Isi lokasi secara manual.');
    } else if (onlineSignal) {
      result.mode = EventMode.online;
      result.location = null; // lokasi fisik sengaja dikosongkan
    } else if (physical != null || offlineSignal) {
      result.mode = EventMode.offline;
      result.location = physical;
      if (physical == null) result.notes.add('Lokasi acara belum ditemukan. Isi lokasi secara manual.');
    } else {
      result.notes.add('Lokasi acara belum ditemukan.');
    }
  }

  static String? _platformFrom(String text) {
    for (final entry in _platformPatterns.entries) {
      if (RegExp(entry.value, caseSensitive: false).hasMatch(text)) return entry.key;
    }
    return null;
  }

  // ------------------------------------------------------------------ Judul

  static bool _isStructural(String line, List<_DateMatch> dates, int index) {
    final lower = line.toLowerCase();
    if (dates.any((d) => d.line == index)) {
      // Baris yang hampir seluruhnya tanggal bukan judul.
      var rest = line;
      for (final d in dates.where((d) => d.line == index).toList().reversed) {
        rest = rest.replaceRange(d.start, d.end, ' ');
      }
      if (rest.replaceAll(RegExp(r'[^A-Za-z]'), '').length < 14) return true;
    }
    if (_timeToken.hasMatch(line) && line.replaceAll(_timeToken, '').replaceAll(RegExp(r'[^A-Za-z]'), '').length < 12) return true;
    if (_url.hasMatch(line)) return true;
    if (RegExp(r'^(tempat|lokasi|venue|location|alamat|hari|tanggal|waktu|pukul|jam|cp|contact|narahubung|info|biaya|htm|fee|price|link|pendaftaran|registrasi|tema|theme|dresscode|syarat)\b', caseSensitive: false).hasMatch(line)) return true;
    if (RegExp(_organizerLabel, caseSensitive: false).hasMatch(line)) return true;
    if (line.contains('@') || RegExp(r'(\+62|\b08\d{8,})').hasMatch(line)) return true;
    final letters = line.replaceAll(RegExp(r'[^A-Za-z]'), '').length;
    if (letters < 5) return true;
    final digits = line.replaceAll(RegExp(r'[^0-9]'), '').length;
    if (digits > letters) return true;
    if (lower.startsWith('rp') || lower.contains('rp.')) return true;
    return false;
  }

  static List<int> _chooseTitle(List<OcrLine> lines, List<_DateMatch> dates, bool hasGeometry) {
    final texts = lines.map((line) => line.text).toList();
    final maxHeight = hasGeometry ? lines.fold<double>(0, (m, l) => l.height > m ? l.height : m) : 0;
    final pageBottom = hasGeometry ? lines.fold<double>(0, (m, l) => l.bottom > m ? l.bottom : m) : 0;

    final scores = <int, double>{};
    for (var i = 0; i < lines.length; i++) {
      final line = texts[i];
      if (_isStructural(line, dates, i)) continue;
      final lower = line.toLowerCase();
      var score = 0.0;
      final words = line.split(' ').where((w) => w.isNotEmpty).length;

      if (_hasAny(lower, _titleKeywords)) score += 40;
      if (words >= 2 && words <= 10) {
        score += 10;
      } else if (words == 1) {
        score -= 10;
      } else if (words > 14) {
        score -= 15;
      }
      final letters = line.replaceAll(RegExp(r'[^A-Za-z]'), '');
      final upper = letters.replaceAll(RegExp(r'[^A-Z]'), '').length;
      if (letters.isNotEmpty && upper / letters.length > 0.7) score += 8;

      if (_hasAny(lower, _titlePenaltyWords)) score -= 40;
      if (_hasAny(lower, _ctaWords)) score -= 30;
      if (RegExp(_organizerStart, caseSensitive: false).hasMatch(line)) score -= 25;

      if (hasGeometry && maxHeight > 0) {
        score += 60 * (lines[i].height / maxHeight);
        final relativeTop = pageBottom > 0 ? lines[i].top / pageBottom : 0;
        if (relativeTop >= 0.04 && relativeTop <= 0.62) score += 15;
        if (relativeTop > 0.78) score -= 20;
      } else {
        score += (10 - i).clamp(0, 10).toDouble();
      }
      scores[i] = score;
    }
    if (scores.isEmpty) return const [];

    final bestIndex = scores.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    if (scores[bestIndex]! < 15) return const [];

    final selected = <int>[bestIndex];
    if (hasGeometry && lines[bestIndex].height > 0) {
      final baseHeight = lines[bestIndex].height;
      bool similar(int index) {
        final candidate = lines[index];
        if (!scores.containsKey(index) || scores[index]! < 0) return false;
        final letters = texts[index].replaceAll(RegExp(r'[^A-Za-z]'), '');
        final upperRatio = letters.isEmpty ? 0 : letters.replaceAll(RegExp(r'[^A-Z]'), '').length / letters.length;
        final minRatio = upperRatio > 0.7 ? 0.5 : 0.75;
        if (candidate.height < baseHeight * minRatio || candidate.height > baseHeight * 1.35) return false;
        return true;
      }

      var top = bestIndex;
      while (top > 0 && selected.length < 4 && similar(top - 1)) {
        final gap = lines[top].top - lines[top - 1].bottom;
        if (gap > baseHeight * 1.0) break;
        selected.insert(0, top - 1);
        top--;
      }
      var bottom = bestIndex;
      while (bottom < lines.length - 1 && selected.length < 4 && similar(bottom + 1)) {
        final gap = lines[bottom + 1].top - lines[bottom].bottom;
        if (gap > baseHeight * 1.0) break;
        selected.add(bottom + 1);
        bottom++;
      }
    }
    return selected;
  }

  // ----------------------------------------------------------- Penyelenggara

  static String? _findOrganizer(List<String> texts, Set<int> titleIndexes) {
    for (var i = 0; i < texts.length; i++) {
      final line = texts[i];
      final withColon = RegExp(_organizerLabel, caseSensitive: false).firstMatch(line);
      final noColon = RegExp(_organizerLabelNoColon, caseSensitive: false).firstMatch(line);
      final match = withColon ?? noColon;
      if (match != null) {
        var value = (match.group(2) ?? '').trim();
        if (value.isEmpty && i + 1 < texts.length) value = texts[i + 1];
        value = _stripQuotes(value);
        if (value.isNotEmpty && value.length <= 90) return value;
      }
    }
    for (var i = 0; i < texts.length; i++) {
      if (titleIndexes.contains(i)) continue;
      final line = texts[i];
      if (line.length > 80 || line.length < 5) continue;
      if (RegExp(_organizerStart, caseSensitive: false).hasMatch(line) && !RegExp(r'\d{1,2}[.:]\d{2}').hasMatch(line) && !_url.hasMatch(line)) {
        return line;
      }
    }
    return null;
  }

  // ---------------------------------------------------------------- Kategori

  static EventCategory? _detectCategory(String title, String all) {
    EventCategory? from(String text) {
      final t = text.toLowerCase();
      bool has(List<String> words) => words.any((w) => RegExp('(?<![a-z])$w').hasMatch(t));
      if (has(['beasiswa', 'scholarship', 'grant', 'bursary'])) return EventCategory.beasiswa;
      if (has(['pertukaran', 'exchange', 'student mobility', 'iisma', 'pmm', 'inbound', 'outbound'])) return EventCategory.pertukaranMahasiswa;
      if (has(['lomba', 'kompetisi', 'competition', 'contest', 'olimpiade', 'hackathon', 'championship', 'cup', 'turnamen', 'call for paper'])) return EventCategory.lomba;
      if (has(['webinar'])) return EventCategory.webinar;
      if (has(['seminar', 'talkshow', 'talk show', 'kuliah umum', 'studium generale', 'sharing session', 'lecture'])) return EventCategory.seminar;
      if (has(['workshop', 'lokakarya', 'masterclass'])) return EventCategory.workshop;
      if (has(['pelatihan', 'training', 'bootcamp', 'diklat', 'bimtek', 'kelas'])) return EventCategory.pelatihan;
      if (has(['konferensi', 'conference', 'simposium', 'symposium', 'summit'])) return EventCategory.konferensi;
      if (has(['open recruitment', 'oprec', 'kepanitiaan', 'organisasi', 'pkkmb', 'ospek', 'ormawa', 'rapat anggota', 'pelantikan', 'kegiatan kampus'])) return EventCategory.organisasi;
      if (has(['program mahasiswa', 'student program', 'kampus mengajar', 'magang', 'internship', 'volunteer', 'relawan'])) return EventCategory.programMahasiswa;
      return null;
    }

    return from(title) ?? from(all);
  }
}
