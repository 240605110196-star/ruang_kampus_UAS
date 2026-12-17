import '../config/app_config.dart';

class PasswordRule {
  final String label;
  final bool Function(String value) test;
  const PasswordRule(this.label, this.test);
}

enum PasswordStrength { empty, weak, fair, good, strong }

class PasswordPolicy {
  PasswordPolicy._();

  static final RegExp _symbol = RegExp(r'[^A-Za-z0-9\s]');

  static final List<PasswordRule> rules = [
    PasswordRule('Minimal ${AppConfig.passwordMinLength} karakter', (v) => v.length >= AppConfig.passwordMinLength),
    PasswordRule('Minimal satu huruf besar (A-Z)', (v) => RegExp(r'[A-Z]').hasMatch(v)),
    PasswordRule('Minimal satu huruf kecil (a-z)', (v) => RegExp(r'[a-z]').hasMatch(v)),
    PasswordRule('Minimal satu angka (0-9)', (v) => RegExp(r'[0-9]').hasMatch(v)),
    PasswordRule('Minimal satu simbol, mis. ! @ # \$ %', (v) => _symbol.hasMatch(v)),
  ];

  static List<bool> evaluate(String value) => rules.map((rule) => rule.test(value)).toList();

  static bool isValid(String value) => evaluate(value).every((ok) => ok);

  static PasswordStrength strength(String value) {
    if (value.isEmpty) return PasswordStrength.empty;
    final passed = evaluate(value).where((ok) => ok).length;
    if (passed < 3) return PasswordStrength.weak;
    if (passed < rules.length) return PasswordStrength.fair;
    return value.length >= 12 ? PasswordStrength.strong : PasswordStrength.good;
  }

  static String strengthLabel(PasswordStrength strength) => switch (strength) {
        PasswordStrength.empty => '',
        PasswordStrength.weak => 'Lemah',
        PasswordStrength.fair => 'Cukup',
        PasswordStrength.good => 'Kuat',
        PasswordStrength.strong => 'Sangat kuat',
      };

  /// Nilai 0.0 - 1.0 untuk indikator.
  static double strengthValue(PasswordStrength strength) => switch (strength) {
        PasswordStrength.empty => 0,
        PasswordStrength.weak => 0.25,
        PasswordStrength.fair => 0.5,
        PasswordStrength.good => 0.75,
        PasswordStrength.strong => 1,
      };
}
