import 'dart:math';

class ProjectAccessCode {
  const ProjectAccessCode._();

  static const _letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const _digits = '0123456789';
  static final _pattern = RegExp(r'^CMRG-[A-Z]{3,4}-\d{4}$');

  static String generate({Random? random}) {
    final source = random ?? Random.secure();
    final prefix = List.generate(
      4,
      (_) => _letters[source.nextInt(_letters.length)],
    ).join();
    final suffix = List.generate(
      4,
      (_) => _digits[source.nextInt(_digits.length)],
    ).join();
    return 'CMRG-$prefix-$suffix';
  }

  static bool hasValidFormat(String value) => _pattern.hasMatch(value.trim());
}
