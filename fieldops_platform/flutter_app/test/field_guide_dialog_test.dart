import 'package:cmrg_data_collect/core/widgets/field_guide_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('guide explains offline collection and location limits', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Builder(builder: (_) => const _GuideLauncher())),
      ),
    );
    await tester.tap(find.text('Open field guide'));
    await tester.pumpAndSettle();

    expect(find.text('CMRG field guide'), findsOneWidget);
    expect(find.textContaining('Confirm your assignment'), findsOneWidget);
    expect(
      find.textContaining('app-killed tracking is not guaranteed'),
      findsOneWidget,
    );
    expect(find.textContaining('Export a recovery copy'), findsOneWidget);

    await tester.tap(find.text('Close guide'));
    await tester.pumpAndSettle();
    expect(find.text('CMRG field guide'), findsNothing);
  });
}

class _GuideLauncher extends StatelessWidget {
  const _GuideLauncher();

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: () => FieldGuideDialog.show(context),
    child: const Text('Open field guide'),
  );
}
