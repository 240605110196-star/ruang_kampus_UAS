import 'package:flutter_test/flutter_test.dart';
import 'package:ruang_kampus/utils/login_policy.dart';
import 'package:ruang_kampus/utils/password_policy.dart';

void main() {
  group('PasswordPolicy', () {
    test('menolak password yang kurang memenuhi aturan', () {
      expect(PasswordPolicy.isValid(''), isFalse);
      expect(PasswordPolicy.isValid('Abc1!'), isFalse); // < 8 karakter
      expect(PasswordPolicy.isValid('abcdefg1!'), isFalse); // tanpa huruf besar
      expect(PasswordPolicy.isValid('ABCDEFG1!'), isFalse); // tanpa huruf kecil
      expect(PasswordPolicy.isValid('Abcdefgh!'), isFalse); // tanpa angka
      expect(PasswordPolicy.isValid('Abcdefg12'), isFalse); // tanpa simbol
    });

    test('menerima password yang memenuhi semua aturan', () {
      expect(PasswordPolicy.isValid('Abcdef1!'), isTrue);
      expect(PasswordPolicy.isValid('Kampus#2027'), isTrue);
    });

    test('indikator tiap aturan dan kekuatan', () {
      expect(PasswordPolicy.evaluate('Abc1!'), [false, true, true, true, true]);
      expect(PasswordPolicy.strength(''), PasswordStrength.empty);
      expect(PasswordPolicy.strength('abc'), PasswordStrength.weak);
      expect(PasswordPolicy.strength('Abcdef1!'), PasswordStrength.good);
      expect(PasswordPolicy.strength('Abcdefgh1234!'), PasswordStrength.strong);
    });
  });

  group('LoginPolicy', () {
    test('tidak ada jeda sebelum 5 kegagalan', () {
      for (var i = 0; i < 5; i++) {
        expect(LoginPolicy.lockFor(i), isNull);
      }
    });

    test('jeda naik bertahap sampai maksimal 5 menit', () {
      expect(LoginPolicy.lockFor(5), const Duration(seconds: 30));
      expect(LoginPolicy.lockFor(6), const Duration(minutes: 1));
      expect(LoginPolicy.lockFor(7), const Duration(minutes: 2));
      expect(LoginPolicy.lockFor(8), const Duration(minutes: 5));
      expect(LoginPolicy.lockFor(40), const Duration(minutes: 5));
    });
  });
}
