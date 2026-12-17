# Setup Firebase untuk RuangKampus

Aplikasi ini **tidak menyertakan** API key, `google-services.json`, atau ID proyek Firebase apa pun.
Semua itu milik proyek Firebase kamu sendiri dan dibuat dengan langkah di bawah.
Selama belum dikonfigurasi, aplikasi menampilkan halaman panduan dan bisa dijalankan dalam **mode lokal**
(tanpa login, data di perangkat seperti versi sebelumnya).

## 1. Buat proyek dan aktifkan layanan
1. Buka <https://console.firebase.google.com> lalu **Add project**.
2. **Build > Authentication > Get started > Sign-in method**: aktifkan **Email/Password**.
3. **Build > Firestore Database > Create database**: pilih mode **production**, lokasi terdekat
   (mis. `asia-southeast2` Jakarta).
4. (Disarankan) **Authentication > Settings > User actions**: pastikan **Email enumeration protection** aktif
   (default pada proyek baru). Ini membuat Firebase tidak membocorkan apakah sebuah email sudah terdaftar.
5. (Opsional) **Authentication > Templates**: ubah bahasa/isi email verifikasi dan reset password ke Bahasa Indonesia.

## 2. Hubungkan aplikasi (tanpa mengarang kredensial)
Di folder proyek:

```
dart pub global activate flutterfire_cli
flutterfire configure --platforms=android
```

- Pilih proyek Firebase milikmu. Application ID Android: `com.ruangkampus.app`.
- Perintah ini **menimpa** `lib/firebase_options.dart` (file di repo hanya placeholder) dan dapat menambahkan
  plugin `com.google.gms.google-services` ke file Gradle Kotlin DSL. Itu normal dan kompatibel dengan AGP 8.11.1.
- Jalankan `flutter clean` lalu `flutter pub get`, kemudian Run.

## 3. Pasang aturan keamanan Firestore
Salin seluruh isi **`firestore.rules`** ke **Firestore Database > Rules**, lalu **Publish**.
Aturan ini memastikan:
- `users/{uid}` dan semua subkoleksinya (`courses`, `tasks`, `agendas`, `saved_events`, `custom_holidays`)
  hanya bisa dibaca/ditulis/dihapus oleh pemilik UID yang sama.
- Profil divalidasi (field yang diizinkan dan batas ukuran).
- `public_events` (data umum) bisa dibaca semua pengguna yang login, tetapi **hanya admin** yang boleh menulis.
  Role admin diberikan lewat *custom claim* `admin: true` memakai Firebase Admin SDK di sisi server
  (bukan dicek di Flutter). Aplikasi ini belum memiliki layar admin; koleksi ini disiapkan untuk tahap berikutnya.
- Semua jalur lain ditolak.

> Uji aturan lewat tab **Rules Playground** atau Firebase Emulator sebelum dipakai secara luas.

## 4. Uji cepat
1. Daftar dengan email dan password yang memenuhi persyaratan -> terima email verifikasi -> buka tautannya.
2. Masuk -> tambah tugas / jadwal / event -> keluar -> daftar akun kedua di perangkat yang sama:
   data akun pertama **tidak boleh** muncul.
3. Matikan internet, buka lagi aplikasi: data yang pernah dimuat tetap tampil (cache Firestore), perubahan
   tersimpan antre dan terkirim saat online.

## Struktur data
```
users/{uid}                       profil (displayName, email, faculty, studyProgram, semester, entryYear,
                                   interests, photoUrl, photoData, createdAt, updatedAt, notificationPreferences)
users/{uid}/courses/{id}          jadwal kuliah
users/{uid}/tasks/{id}            tugas kuliah
users/{uid}/agendas/{id}          event/agenda pribadi (hasil OCR poster, teks WhatsApp, atau manual)
users/{uid}/saved_events/{id}     disiapkan untuk event publik yang disimpan
users/{uid}/custom_holidays/{id}  hari libur kampus/pribadi
public_events/{id}                data umum (hanya admin yang menulis)
```
Password **tidak pernah** disimpan di Firestore, SharedPreferences, maupun database aplikasi.

## Catatan desain
- **Foto profil**: disimpan sebagai gambar kecil (maks. ±180 KB, sisi terpanjang 384 px) di dokumen profil
  (`photoData`), bukan di Firebase Storage, karena Storage pada proyek baru memerlukan paket berbayar (Blaze).
  Field `photoUrl` disediakan bila nanti pindah ke Storage.
- **Pembatasan login gagal**: 5x gagal berturut-turut -> jeda 30 dtk, lalu 1 mnt, 2 mnt, maksimal 5 mnt.
  Hitungan direset saat login berhasil atau bila 1 jam tanpa kegagalan baru. Akun tidak pernah dikunci permanen.
  Ini hanya lapisan kenyamanan di aplikasi; perlindungan utama adalah pembatasan laju Firebase Authentication di server.
- **Pesan netral**: login gagal selalu "Email atau password tidak sesuai"; lupa password selalu "Jika email terdaftar...";
  pendaftaran dengan email yang sudah dipakai tidak menyebut bahwa email tersebut terdaftar.
- **Data lama** (SharedPreferences dari sebelum fitur akun): saat pertama masuk, aplikasi menawarkan
  *Impor / Nanti saja / Hapus data lama*. Setelah diimpor, data lama dihapus dari perangkat.
- **OCR poster** memakai Google ML Kit Text Recognition (berjalan di perangkat). Tidak ada pengambilan data
  otomatis dari Instagram/media sosial dan tidak ada akses ke pesan WhatsApp; pengguna menempel teks sendiri.
