import 'dart:convert';

import 'package:image_picker/image_picker.dart';

import '../config/app_config.dart';

class PhotoPickResult {
  final String? base64;
  final String? error;
  const PhotoPickResult({this.base64, this.error});
}

/// Memilih foto profil dari galeri dan mengecilkannya agar muat di dokumen profil
/// (tanpa Firebase Storage, yang memerlukan paket berbayar pada proyek baru).
class PhotoService {
  PhotoService._();

  static Future<PhotoPickResult> pickProfilePhoto({ImageSource source = ImageSource.gallery}) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: AppConfig.profilePhotoMaxDimension.toDouble(),
        maxHeight: AppConfig.profilePhotoMaxDimension.toDouble(),
        imageQuality: 70,
      );
      if (file == null) return const PhotoPickResult();
      final bytes = await file.readAsBytes();
      if (bytes.length > AppConfig.profilePhotoMaxBytes) {
        return const PhotoPickResult(error: 'Ukuran foto terlalu besar. Pilih foto lain yang lebih kecil.');
      }
      return PhotoPickResult(base64: base64Encode(bytes));
    } catch (_) {
      return const PhotoPickResult(error: 'Foto belum dapat dipilih. Periksa izin akses galeri lalu coba lagi.');
    }
  }
}
