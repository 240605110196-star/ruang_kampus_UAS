/// Konfigurasi terpusat RuangKampus.
/// Ubah nilai di sini; jangan menulis ulang angka yang sama di banyak file.
class AppConfig {
  AppConfig._();

  // ---- Kalender ----
  /// Berapa tahun ke belakang dari tahun berjalan yang dapat dipilih.
  static const int calendarYearsBack = 5;

  /// Berapa tahun ke depan dari tahun berjalan yang dapat dipilih.
  static const int calendarYearsForward = 10;

  static int firstYear([DateTime? now]) => (now ?? DateTime.now()).year - calendarYearsBack;
  static int lastYear([DateTime? now]) => (now ?? DateTime.now()).year + calendarYearsForward;

  static List<int> yearOptions([DateTime? now]) => [
        for (var year = firstYear(now); year <= lastYear(now); year++) year,
      ];

  // ---- Login ----
  /// Jumlah gagal login berturut-turut sebelum jeda pertama diberlakukan.
  static const int loginFailuresBeforeLock = 5;

  /// Durasi jeda bertahap (detik): 30 dtk, 1 mnt, 2 mnt, lalu maksimal 5 mnt.
  static const List<int> loginLockSeconds = [30, 60, 120, 300];

  /// Jeda minimal antar pengiriman ulang email verifikasi (detik).
  static const int resendVerificationCooldownSeconds = 60;

  // ---- Password ----
  static const int passwordMinLength = 8;

  // ---- Profil ----
  /// Batas ukuran foto profil (setelah dikompres) yang disimpan di dokumen profil.
  static const int profilePhotoMaxBytes = 180 * 1024;
  static const int profilePhotoMaxDimension = 384;

  static const List<String> interestOptions = [
    'Beasiswa',
    'Seminar',
    'Workshop',
    'Lomba',
    'Organisasi',
    'Program internasional',
  ];
}
