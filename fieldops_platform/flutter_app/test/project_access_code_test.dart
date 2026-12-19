import 'dart:math';

import 'package:cmrg_data_collect/data/project_access_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('generates uppercase CMRG project codes in the advertised format', () {
    final code = ProjectAccessCode.generate(random: Random(4));

    expect(code, matches(RegExp(r'^CMRG-[A-Z]{4}-\d{4}$')));
    expect(ProjectAccessCode.hasValidFormat(code), isTrue);
  });

  test('does not accept malformed project codes as valid identifiers', () {
    expect(ProjectAccessCode.hasValidFormat('CMRG-LAG-4821'), isTrue);
    expect(ProjectAccessCode.hasValidFormat('cmrg-LAG-4821'), isFalse);
    expect(ProjectAccessCode.hasValidFormat('CMRG-LAG-482'), isFalse);
    expect(ProjectAccessCode.hasValidFormat('CMRG-LAG-4821\n'), isTrue);
  });
}
