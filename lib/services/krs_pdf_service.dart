import 'dart:typed_data';

import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../models/course.dart';

class KrsParseResult {
  final List<Course> courses;
  final String semester;
  final String academicYear;
  final String extractedText;

  const KrsParseResult({
    required this.courses,
    required this.semester,
    required this.academicYear,
    required this.extractedText,
  });
}

class _PdfWord {
  final String text;
  final double x;
  final double y;
  const _PdfWord(this.text, this.x, this.y);
}

class KrsPdfService {
  Future<KrsParseResult> parse(Uint8List bytes) async {
    final document = PdfDocument(inputBytes: bytes);
    try {
      final extractor = PdfTextExtractor(document);
      final rawText = extractor.extractText(layoutText: true);

      // PDF hasil cetak browser (mis. SIAKAD) menyimpan teks per potongan
      // karena kerning huruf (AR|TIFICIAL, PR|OGRAMMING). Potongan itu harus
      // disambung kembali berdasarkan jarak antar-huruf, bukan diberi spasi.
      final lines = extractor.extractTextLines();
      final words = <_PdfWord>[];
      final textLines = <String>[];
      for (final line in lines) {
        final merged = _mergeFragments(line);
        words.addAll(merged);
        if (merged.isNotEmpty) {
          textLines.add(merged.map((word) => word.text).join(' '));
        }
      }
      final text = textLines.isEmpty ? _tidyText(rawText) : textLines.join('\n');

      final semesterPattern = RegExp(
        r'Semester\s*,?\s*Tahun\s*:?\s*([A-Za-z]+)\s*,?\s*(\d{4}\s*/\s*\d{4})',
        caseSensitive: false,
      );
      final semesterMatch = semesterPattern.firstMatch(text) ?? semesterPattern.firstMatch(rawText);
      final semester = semesterMatch?.group(1)?.trim() ?? '';
      final academicYear = semesterMatch?.group(2)?.replaceAll(' ', '') ?? '';

      var courses = _parseRowsByPosition(words, semester, academicYear);
      if (courses.isEmpty) {
        courses = _parseRowsByText(text, semester, academicYear);
      }
      if (courses.isEmpty) {
        courses = _parseRowsByText(rawText, semester, academicYear);
      }

      return KrsParseResult(
        courses: courses,
        semester: semester,
        academicYear: academicYear,
        extractedText: text,
      );
    } finally {
      document.dispose();
    }
  }

  /// Menyambung potongan teks dalam satu baris menjadi kata utuh.
  /// Celah antar-huruf akibat kerning bernilai ~0 atau negatif, sedangkan spasi
  /// asli selebar kira-kira 0,25 em. Potongan disambung bila celahnya < 0,15 em.
  List<_PdfWord> _mergeFragments(TextLine line) {
    final fragments = <_PdfWord>[];
    final rights = <double>[];
    final sizes = <double>[];
    for (final word in line.wordCollection) {
      final value = word.text.trim();
      if (value.isEmpty) continue;
      fragments.add(_PdfWord(value, word.bounds.left, word.bounds.top));
      rights.add(word.bounds.right);
      sizes.add(word.fontSize > 0 ? word.fontSize : 10.0);
    }
    if (fragments.isEmpty) return const [];

    final order = List<int>.generate(fragments.length, (i) => i)
      ..sort((a, b) {
        final byX = fragments[a].x.compareTo(fragments[b].x);
        return byX != 0 ? byX : fragments[a].y.compareTo(fragments[b].y);
      });

    final result = <_PdfWord>[];
    var text = fragments[order.first].text;
    var left = fragments[order.first].x;
    var top = fragments[order.first].y;
    var right = rights[order.first];
    for (final index in order.skip(1)) {
      final fragment = fragments[index];
      final gap = fragment.x - right;
      final sameRow = (fragment.y - top).abs() < 3;
      if (sameRow && gap < sizes[index] * 0.15) {
        text += fragment.text;
        if (rights[index] > right) right = rights[index];
      } else {
        result.add(_PdfWord(text, left, top));
        text = fragment.text;
        left = fragment.x;
        top = fragment.y;
        right = rights[index];
      }
    }
    result.add(_PdfWord(text, left, top));
    return result;
  }

  /// Merapikan teks mentah: spasi ganda, spasi sebelum tanda baca.
  String _tidyText(String value) => value
      .replaceAll('\r', '\n')
      .replaceAll(RegExp(r'[ \t]+'), ' ')
      .replaceAllMapped(RegExp(r' +([.,:;])'), (match) => match.group(1)!)
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();

  /// Parser posisi ini dibuat berdasarkan layout tabel Kartu Program Studi
  /// SIAKAD UIN Malang yang kolom-kolomnya memiliki koordinat stabil.
  /// Untuk PDF dari kampus lain, pengguna tetap dapat memperbaiki hasil
  /// melalui layar review atau menambahkan mata kuliah secara manual.
  List<Course> _parseRowsByPosition(List<_PdfWord> words, String semester, String academicYear) {
    final sorted = [...words]..sort((a, b) => a.y.compareTo(b.y));
    final starts = <double>[];

    for (final word in sorted) {
      if (word.x > 95 || !RegExp(r'^\d{1,2}$').hasMatch(word.text)) continue;
      final sameLineHasCode = sorted.any((candidate) =>
          candidate.x >= 92 && candidate.x < 165 &&
          (candidate.y - word.y).abs() < 4 &&
          RegExp(r'^[A-Z0-9]{8,14}$', caseSensitive: false).hasMatch(candidate.text));
      if (sameLineHasCode && !starts.any((top) => (top - word.y).abs() < 4)) {
        starts.add(word.y);
      }
    }

    starts.sort();
    final result = <Course>[];
    final seen = <String>{};

    for (var i = 0; i < starts.length; i++) {
      final rowTop = starts[i];
      // Kolom jam biasanya tercetak sedikit di atas baseline angka baris
      // berikutnya, karena jam awal/akhir berada pada dua baris teks.
      final rowBottom = i + 1 < starts.length ? starts[i + 1] - 15 : rowTop + 18;
      final row = sorted.where((word) => word.y >= rowTop - 16 && word.y < rowBottom - 1).toList();

      String column(double left, double right) {
        final selected = row.where((word) => word.x >= left && word.x < right).toList()
          ..sort((a, b) {
            final y = a.y.compareTo(b.y);
            return y != 0 ? y : a.x.compareTo(b.x);
          });
        return selected.map((word) => word.text).join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
      }

      final code = column(92, 165).split(' ').firstWhere(
            (value) => RegExp(r'^[A-Z0-9]{8,14}$', caseSensitive: false).hasMatch(value),
            orElse: () => '',
          );
      if (code.isEmpty) continue;

      final courseName = _cleanField(column(165, 337));
      final creditsText = column(330, 371).split(' ').firstWhere((value) => RegExp(r'^\d$').hasMatch(value), orElse: () => '0');
      final credits = int.tryParse(creditsText) ?? 0;
      final lecturer = _cleanField(column(370, 540));
      final dayText = column(535, 590).toLowerCase();
      final day = RegExp(r'(senin|selasa|rabu|kamis|jumat|sabtu|minggu)').firstMatch(dayText)?.group(1) ?? '';
      final weekday = _weekdayNumber(day);
      final timeValues = <_PdfWord>[];
      for (final word in row.where((word) => word.x >= 585 && word.x < 655)) {
        for (final match in RegExp(r'\d{1,2}[.:]\d{2}').allMatches(word.text)) {
          timeValues.add(_PdfWord(match.group(0)!, word.x, word.y));
        }
      }
      timeValues.sort((a, b) {
        final y = a.y.compareTo(b.y);
        return y != 0 ? y : a.x.compareTo(b.x);
      });
      if (timeValues.length < 2 || weekday == 0 || courseName.isEmpty) continue;
      final startTime = timeValues.first.text.replaceAll('.', ':');
      final endTime = timeValues.last.text.replaceAll('.', ':');
      final sectionParts = column(655, 695).split(' ');
      final section = sectionParts.isEmpty ? '' : sectionParts.first;
      final room = _cleanField(column(695, 900));

      final key = '$code-$weekday-$startTime-$section';
      if (!seen.add(key)) continue;
      result.add(Course(
        id: 'krs-$code-${result.length}-${DateTime.now().microsecondsSinceEpoch}',
        code: code,
        name: courseName,
        credits: credits,
        lecturer: lecturer,
        weekday: weekday,
        startTime: startTime,
        endTime: endTime,
        section: section,
        room: room,
        semester: semester,
        academicYear: academicYear,
      ));
    }
    return result;
  }

  List<Course> _parseRowsByText(String text, String semester, String academicYear) {
    final cleaned = text.replaceAll('\r', '\n').replaceAll(RegExp(r'[\t ]+'), ' ');
    final dayPattern = r'(Senin|Selasa|Rabu|Kamis|Jumat|Sabtu|Minggu)';
    final rowPattern = RegExp(
      r'(\d{1,2})\s+([A-Z0-9]{8,14})\s+(.+?)\s+([0-9])\s+(.+?)\s+' +
          dayPattern +
          r'\s+(\d{2}[.:]\d{2})\s*-\s*(\d{2}[.:]\d{2})\s+([A-Z0-9]+)\s+(.+?)(?=\s+\d{1,2}\s+[A-Z0-9]{8,14}\s+|$)',
      caseSensitive: false,
      dotAll: true,
    );

    final results = <Course>[];
    final seen = <String>{};
    for (final match in rowPattern.allMatches(cleaned)) {
      final code = match.group(2)!.trim();
      final name = _cleanField(match.group(3)!);
      final credits = int.tryParse(match.group(4)!) ?? 0;
      final lecturer = _cleanField(match.group(5)!);
      final day = match.group(6)!.toLowerCase();
      final start = match.group(7)!.replaceAll('.', ':');
      final end = match.group(8)!.replaceAll('.', ':');
      final section = match.group(9)!.trim();
      final room = _cleanField(match.group(10)!);
      final weekday = _weekdayNumber(day);
      if (weekday == 0 || name.isEmpty || credits == 0) continue;
      final key = '$code-$weekday-$start-$section';
      if (!seen.add(key)) continue;
      results.add(Course(
        id: 'krs-$code-${results.length}-${DateTime.now().microsecondsSinceEpoch}',
        code: code,
        name: name,
        credits: credits,
        lecturer: lecturer,
        weekday: weekday,
        startTime: start,
        endTime: end,
        section: section,
        room: room,
        semester: semester,
        academicYear: academicYear,
      ));
    }
    return results;
  }

  String _cleanField(String value) => value
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAllMapped(RegExp(r' +([.,])'), (match) => match.group(1)!)
      .trim();

  int _weekdayNumber(String day) {
    const map = {
      'senin': 1,
      'selasa': 2,
      'rabu': 3,
      'kamis': 4,
      'jumat': 5,
      'sabtu': 6,
      'minggu': 7,
    };
    return map[day] ?? 0;
  }
}
