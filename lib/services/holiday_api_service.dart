import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/holiday_entry.dart';
import 'local_storage.dart';

/// Hasil pemuatan hari libur nasional untuk satu tahun.
class HolidayLoadResult {
  final List<HolidayEntry> entries;

  /// Data berasal dari cache di perangkat.
  final bool fromCache;

  /// Server tidak dapat dihubungi sehingga cache dipakai sebagai cadangan.
  final bool offlineFallback;

  /// API tidak menyediakan data untuk tahun tersebut.
  final bool unavailable;

  const HolidayLoadResult({
    required this.entries,
    this.fromCache = false,
    this.offlineFallback = false,
    this.unavailable = false,
  });
}

class HolidayApiService {
  static const _baseUrl = 'https://nagerholidays.com/api/v4/Holidays/ID';

  /// Memuat satu tahun. Cache per tahun ditampilkan lebih dulu; API hanya dipanggil bila
  /// tahun tersebut belum ada di cache (atau saat [forceRefresh]). Tidak mengasumsikan API
  /// selalu punya data untuk semua tahun.
  Future<HolidayLoadResult> loadYear(int year, {bool forceRefresh = false}) async {
    final cachedRows = await LocalStorage.loadHolidayApiCache(year);
    final cached = (cachedRows == null || cachedRows.isEmpty) ? null : _convertRows(cachedRows);

    if (!forceRefresh && cached != null) {
      return HolidayLoadResult(entries: cached, fromCache: true);
    }

    try {
      final uri = Uri.parse('$_baseUrl/$year');
      final response = await http.get(uri, headers: {'Accept': 'application/json'}).timeout(
            const Duration(seconds: 20),
          );

      if (response.statusCode == 404 || response.statusCode == 204) {
        if (cached != null) return HolidayLoadResult(entries: cached, fromCache: true);
        return const HolidayLoadResult(entries: [], unavailable: true);
      }
      if (response.statusCode != 200) {
        throw Exception('API hari libur mengembalikan HTTP ${response.statusCode}.');
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! List) {
        throw Exception('Format jawaban API hari libur tidak dikenali.');
      }

      final rows = decoded.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList();
      final converted = _convertRows(rows);
      if (converted.isEmpty) {
        if (cached != null) return HolidayLoadResult(entries: cached, fromCache: true);
        return const HolidayLoadResult(entries: [], unavailable: true);
      }
      await LocalStorage.saveHolidayApiCache(year, rows);
      return HolidayLoadResult(entries: converted);
    } catch (_) {
      if (cached != null) {
        return HolidayLoadResult(entries: cached, fromCache: true, offlineFallback: true);
      }
      rethrow;
    }
  }

  /// Kompatibilitas dengan pemanggil lama.
  Future<List<HolidayEntry>> getHolidaysForYear(int year, {bool forceRefresh = false}) async {
    final result = await loadYear(year, forceRefresh: forceRefresh);
    return result.entries;
  }

  List<HolidayEntry> _convertRows(List<Map<String, dynamic>> rows) {
    final results = <HolidayEntry>[];
    for (final row in rows) {
      final date = DateTime.tryParse((row['date'] ?? '').toString());
      if (date == null) continue;
      final national = row['nationalHoliday'] == true;
      final types = row['holidayTypes'] ?? row['types'];
      final isPublic = types is List && types.any((type) => type.toString().toLowerCase() == 'public');
      if (!national && !isPublic) continue;

      final localName = (row['localName'] ?? '').toString().trim();
      final englishName = (row['name'] ?? '').toString().trim();
      results.add(
        HolidayEntry(
          id: 'nager-${date.year}-${date.month}-${date.day}-${localName.hashCode}',
          date: DateTime(date.year, date.month, date.day),
          name: localName.isNotEmpty ? localName : englishName,
          description: englishName.isNotEmpty && englishName != localName ? englishName : 'Hari libur nasional Indonesia dari Nager Holidays API.',
          kind: HolidayKind.national,
          editable: false,
        ),
      );
    }
    return results;
  }
}
