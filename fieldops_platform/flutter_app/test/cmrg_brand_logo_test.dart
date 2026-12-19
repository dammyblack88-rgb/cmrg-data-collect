import 'package:cmrg_data_collect/core/widgets/cmrg_brand_logo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('renders the registration badge and six matrix squares', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: CmrgBrandLogo())),
    );

    expect(find.text('CMRG Ltd'), findsOneWidget);
    expect(find.text('RC37852'), findsOneWidget);
    for (var index = 0; index < 6; index++) {
      expect(find.byKey(ValueKey('cmrg-matrix-square-$index')), findsOneWidget);
    }

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
