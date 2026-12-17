# Catatan implementasi

- Menu Panduan berisi konten pengantar umum untuk mahasiswa; pengguna bisa mencari, membuka detail, dan menyimpan nama/program studi di halaman Profil.
- Kalender memuat libur nasional berdasarkan `nationalHoliday == true` atau tipe `Public` yang dikembalikan Nager Holidays API v4.
- Cache API dipisah per tahun; data buatan pengguna berada di key storage terpisah.
- Pengguna dapat mengubah/menghapus libur kampus dan pribadi, tetapi tidak mengubah entry dari API.
- PDF KRS diekstrak menggunakan `PdfTextExtractor`. Hanya baris yang memiliki nama hari dan rentang waktu dikenali sebagai jadwal kelas. Baris non-jadwal seperti KKM yang tidak memiliki jam akan dilewati.
- Hasil ekstraksi ditampilkan dalam dialog review. Semua item masih dapat diedit sebelum disimpan.
- Deadline semiotomatis adalah saran: hari kuliah pada pekan berikutnya pukul 23.59. Pengguna harus memeriksa tanggal dan jam berdasarkan instruksi dosen.
- Notifikasi kelas menggunakan pengulangan mingguan dengan `DateTimeComponents.dayOfWeekAndTime`, 30 menit sebelum kelas. Deadline tugas menggunakan pengingat sekali pada 24 jam dan 2 jam sebelumnya.
