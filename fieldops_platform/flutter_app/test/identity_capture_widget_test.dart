import 'package:cmrg_data_collect/app.dart';
import 'package:cmrg_data_collect/data/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('assignment card exposes the selfie human-review action', (
    tester,
  ) async {
    var opened = false;
    final assignment = Assignment(
      id: 8,
      projectId: 3,
      formId: 4,
      formVersionId: 5,
      enumeratorId: 7,
      status: 'active',
      targetCount: 0,
      instructions: '',
      instructionsAcknowledgedAt: null,
      projectName: 'Field project',
      formTitle: 'Household survey',
      enumeratorName: 'Enumerator',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AssignmentCard(
            assignment: assignment,
            canManage: false,
            onOpenQuestionnaire: () {},
            onCaptureIdentity: () => opened = true,
            onSaveInstructions: (_) async {},
            onAcknowledge: () async {},
            onChangeStatus: (_) async {},
            onChangeTarget: (_) async {},
          ),
        ),
      ),
    );

    final action = find.byKey(const Key('capture-identity-8'));
    expect(action, findsOneWidget);
    await tester.tap(action);
    expect(opened, isTrue);
  });

  testWidgets('managers can complete an assignment', (tester) async {
    String? updatedStatus;
    final assignment = Assignment(
      id: 8,
      projectId: 3,
      formId: 4,
      formVersionId: 5,
      enumeratorId: 7,
      status: 'paused',
      targetCount: 0,
      instructions: '',
      instructionsAcknowledgedAt: null,
      projectName: 'Field project',
      formTitle: 'Household survey',
      enumeratorName: 'Enumerator',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AssignmentCard(
            assignment: assignment,
            canManage: true,
            onOpenQuestionnaire: () {},
            onSaveInstructions: (_) async {},
            onAcknowledge: () async {},
            onChangeStatus: (status) async {
              updatedStatus = status;
            },
            onChangeTarget: (_) async {},
          ),
        ),
      ),
    );

    await tester.tap(find.text('Complete assignment'));
    await tester.pumpAndSettle();
    expect(updatedStatus, 'completed');
  });
}
