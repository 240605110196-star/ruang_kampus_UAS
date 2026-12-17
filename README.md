# Ruang Kampus

Ruang Kampus adalah aplikasi Android pendamping mahasiswa berbasis Flutter yang dirancang untuk membantu mengelola jadwal perkuliahan, tugas akademik, kalender kegiatan, serta informasi seputar dunia kampus.

## 🚀 Fitur Utama

### 1. Impor Jadwal Kuliah dari PDF KRS
- Ekstraksi otomatis jadwal kuliah dari dokumen PDF KRS (SIAKAD).
- Mengidentifikasi mata kuliah, SKS, dosen pengampu, hari, jam, kelas, dan ruang secara otomatis.
- Menyediakan pratinjau dan form pengeditan data sebelum disimpan.
- Fitur penambahan dan pengeditan jadwal perkuliahan secara manual.

### 2. Kalender & Hari Libur
- Tampilan kalender bulanan interaktif.
- Integrasi data hari libur nasional (via Nager Holidays API) dengan sistem caching offline.
- Penanda khusus untuk hari libur nasional, libur kampus/pribadi, deadline tugas, dan event.
- Fitur penambahan dan pengisian hari libur kampus/pribadi secara kustom.

### 3. Manajemen Tugas & Pengingat
- Pembuatan daftar tugas berdasarkan mata kuliah yang sudah diimpor.
- Fitur rekomendasi otomatis deadline (default H+7 pada jam perkuliahan).
- Notifikasi pengingat lokal (1 hari dan 2 jam sebelum deadline).
- Filter status tugas (Belum Dikerjakan, Sedang Dikerjakan, Selesai).

### 4. Agenda & Event Kampus
- Manajemen agenda kegiatan pribadi dan organisasi.
- Dukungan ekstraksi teks dari poster kegiatan menggunakan OCR (Google ML Kit).
- Input agenda dari teks/pesan WhatsApp secara fleksibel.
- Katalog sumber informasi event mahasiswa.

### 5. Manajemen Akun & Profil
- Otentikasi berbasis Firebase (Registrasi, Login, Verifikasi Email, Lupa Password).
- Sinkronisasi data pengguna secara tertutup (multi-device) via Cloud Firestore.
- Dukungan mode lokal (tanpa akun/offline) untuk privasi dan kemudahan penggunaan.
- Pengaturan profil pengguna dan opsi preferensi notifikasi.

---

## 🛠️ Teknologi & Modul Utama

- **Framework:** [Flutter](https://flutter.dev) (Dart SDK `>=3.7.0`)
- **Backend / Auth / Database:** Firebase Auth & Cloud Firestore
- **Kalender:** `table_calendar`
- **PDF Processing:** `syncfusion_flutter_pdf`
- **OCR Text Recognition:** `google_mlkit_text_recognition`
- **Penyimpanan Lokal:** `shared_preferences`
- **Notifikasi:** `flutter_local_notifications` + `timezone`

---

## ⚙️ Persyaratan Sistem

- **Flutter SDK:** versi 3.7.0 atau terbaru
- **Android Studio** & **Android SDK Platform 35**
- **JDK:** Version 17
- **Target OS:** Android 7.0 (API level 24) ke atas

---

## 💻 Cara Menjalankan Proyek

1. **Clone repository ini:**
   ```bash
   git clone https://github.com/username/ruang-kampus.git
   cd ruang-kampus
   ```

2. **Dapatkan dependencies proyek:**
   ```bash
   flutter pub get
   ```

3. **Jalankan aplikasi:**
   ```bash
   flutter run
   ```

> **Catatan Firebase:**  
> Untuk mengaktifkan fitur login dan sinkronisasi akun, pastikan Anda telah mengonfigurasi Firebase menggunakan `flutterfire configure`. Panduan lengkap setup Firebase dapat dilihat pada dokumen [docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md). Tanpa konfigurasi Firebase, aplikasi akan berjalan penuh dalam mode lokal.

---

## 📁 Struktur Direktori

```text
ruang_kampus/
├── android/              # Konfigurasi proyek Android (Gradle, Manifest)
├── assets/               # Asset statis (JSON, gambar, data event)
├── docs/                 # Dokumentasi teknis & panduan setup Firebase
├── lib/
│   ├── config/           # Konfigurasi aplikasi & konstanta
│   ├── models/           # Data model (Course, Task, Event, UserProfile, dsb)
│   ├── screens/          # Halaman UI (Auth, Home, Calendar, Tasks, Events, Profile)
│   ├── services/         # Logic & service (KRS PDF, Holiday API, AuthService, LocalStorage)
│   └── main.dart         # Entry point aplikasi
└── pubspec.yaml          # Dependencies & konfigurasi Flutter
```

---

## 📄 Lisensi

Proyek ini dikembangkan untuk keperluan akademik dan pembelajaran. Penggunaan library pihak ketiga tunduk pada lisensi masing-masing (seperti Syncfusion Community License untuk komponen PDF).
