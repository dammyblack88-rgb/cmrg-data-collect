import 'package:cmrg_data_collect/data/models.dart';
import 'package:cmrg_data_collect/data/offline_collection_store.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryOfflineCollectionStorage implements OfflineCollectionStorage {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

void main() {
  late MemoryOfflineCollectionStorage storage;
  late SecureOfflineCollectionStore store;

  setUp(() {
    storage = MemoryOfflineCollectionStorage();
    store = SecureOfflineCollectionStore(storage: storage);
  });

  test(
    'offline assignments and pinned questionnaires are user/version scoped',
    () async {
      const assignment = Assignment(
        id: 7,
        projectId: 3,
        formId: 5,
        formVersionId: 12,
        enumeratorId: 42,
        status: 'active',
        targetCount: 20,
        instructions: 'Visit the north zone.',
        instructionsAcknowledgedAt: null,
        projectName: 'North zone',
        formTitle: 'Short Interview',
        enumeratorName: 'Field Enumerator',
        formVersionNumber: 2,
      );
      const questionnaire = QuestionnaireVersion(
        id: 5,
        versionId: 12,
        versionNumber: 2,
        title: 'Short Interview',
        schema: {
          'fields': [
            {'name': 'respondent_name', 'type': 'text'},
          ],
          'groups': [],
        },
        geofenceEnabled: false,
      );

      await store.writeAssignments(42, [assignment]);
      await store.writeQuestionnaire(
        userId: 42,
        assignmentId: assignment.id,
        questionnaire: questionnaire,
      );

      final assignments = await store.readAssignments(42);
      expect(assignments, hasLength(1));
      expect(assignments!.single.id, assignment.id);
      expect(await store.readAssignments(19), isNull);
      expect(
        (await store.readQuestionnaire(
          userId: 42,
          assignmentId: 7,
          formId: 5,
          versionId: 12,
        ))?.title,
        questionnaire.title,
      );
      expect(
        await store.readQuestionnaire(
          userId: 42,
          assignmentId: 7,
          formId: 5,
          versionId: 13,
        ),
        isNull,
      );
      expect(
        await store.readQuestionnaire(
          userId: 19,
          assignmentId: 7,
          formId: 5,
          versionId: 12,
        ),
        isNull,
      );
    },
  );

  test(
    'refuses to cache assignments belonging to another enumerator',
    () async {
      const assignment = Assignment(
        id: 7,
        projectId: 3,
        formId: 5,
        formVersionId: 12,
        enumeratorId: 19,
        status: 'active',
        targetCount: 20,
        instructions: '',
        instructionsAcknowledgedAt: null,
        projectName: 'North zone',
        formTitle: 'Short Interview',
        enumeratorName: 'Another Enumerator',
        formVersionNumber: 2,
      );

      await expectLater(
        store.writeAssignments(42, [assignment]),
        throwsArgumentError,
      );
    },
  );
}
