import 'dart:convert';
import 'dart:io';

import 'package:cmrg_data_collect/data/drift_offline_collection_store.dart';
import 'package:cmrg_data_collect/data/models.dart';
import 'package:cmrg_data_collect/data/offline_collection_store.dart';
import 'package:cmrg_data_collect/data/offline_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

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

const _assignment = Assignment(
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

const _questionnaire = QuestionnaireVersion(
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

void main() {
  late Directory directory;
  late DriftOfflineCollectionStore current;

  DriftOfflineCollectionStore createCurrent() {
    return DriftOfflineCollectionStore(
      (userId) => OfflineDatabase.open(
        path: '${directory.path}${Platform.pathSeparator}offline-$userId.db',
        keyHex: userId.toRadixString(16).padLeft(64, '0'),
      ),
    );
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'cmrg-drift-offline-store-',
    );
    current = createCurrent();
  });

  tearDown(() async {
    await current.close();
    await directory.delete(recursive: true);
  });

  test(
    'persists user-scoped assignments and pinned questionnaire versions',
    () async {
      await current.writeAssignments(42, [_assignment]);
      await current.writeQuestionnaire(
        userId: 42,
        assignmentId: _assignment.id,
        questionnaire: _questionnaire,
      );

      expect((await current.readAssignments(42))?.single.id, _assignment.id);
      expect(await current.readAssignments(19), isNull);
      expect(
        (await current.readQuestionnaire(
          userId: 42,
          assignmentId: 7,
          formId: 5,
          versionId: 12,
        ))?.title,
        _questionnaire.title,
      );
      expect(
        await current.readQuestionnaire(
          userId: 42,
          assignmentId: 7,
          formId: 5,
          versionId: 13,
        ),
        isNull,
      );
    },
  );

  test('stores ciphertext and reopens only with the account key', () async {
    await current.writeAssignments(42, [_assignment]);
    await current.close();

    final path = '${directory.path}${Platform.pathSeparator}offline-42.db';
    final bytes = await File(path).readAsBytes();
    expect(
      utf8.decode(bytes.take(16).toList(), allowMalformed: true),
      isNot('SQLite format 3\u0000'),
    );

    current = createCurrent();
    expect((await current.readAssignments(42))?.single.id, _assignment.id);
    await current.close();

    final wrongKey = OfflineDatabase.open(
      path: path,
      keyHex: 'f'.padRight(64, 'f'),
    );
    await expectLater(wrongKey, throwsA(isA<Exception>()));
  });

  test('migrates legacy secure-cache entries after encrypted write', () async {
    final storage = MemoryOfflineCollectionStorage();
    final legacy = SecureOfflineCollectionStore(storage: storage);
    final migrating = MigratingOfflineCollectionStore(
      current: current,
      legacy: legacy,
    );
    await legacy.writeAssignments(42, [_assignment]);
    await legacy.writeQuestionnaire(
      userId: 42,
      assignmentId: _assignment.id,
      questionnaire: _questionnaire,
    );

    expect((await migrating.readAssignments(42))?.single.id, _assignment.id);
    expect(
      (await migrating.readQuestionnaire(
        userId: 42,
        assignmentId: 7,
        formId: 5,
        versionId: 12,
      ))?.title,
      _questionnaire.title,
    );
    expect(storage.values, isEmpty);
    expect((await current.readAssignments(42))?.single.id, _assignment.id);
  });

  test('rejects assignments owned by another user', () async {
    await expectLater(
      current.writeAssignments(19, [_assignment]),
      throwsArgumentError,
    );
  });

  test(
    'upgrades the prior encrypted schema without losing assignments',
    () async {
      final path = '${directory.path}${Platform.pathSeparator}offline-42.db';
      final keyHex = 42.toRadixString(16).padLeft(64, '0');
      final legacyDatabase = sqlite3.open(path);
      legacyDatabase
        ..execute('PRAGMA key = "x\'$keyHex\'";')
        ..execute(
          'CREATE TABLE cached_assignment_lists '
          '(user_id INTEGER NOT NULL PRIMARY KEY, payload TEXT NOT NULL)',
        )
        ..execute(
          'CREATE TABLE cached_questionnaires ('
          'user_id INTEGER NOT NULL, assignment_id INTEGER NOT NULL, '
          'form_id INTEGER NOT NULL, version_id INTEGER NOT NULL, '
          'payload TEXT NOT NULL, '
          'PRIMARY KEY (user_id, assignment_id, form_id, version_id))',
        )
        ..execute(
          'INSERT INTO cached_assignment_lists (user_id, payload) '
          'VALUES (?, ?)',
          [
            42,
            jsonEncode([_assignment.toJson()]),
          ],
        )
        ..execute('PRAGMA user_version = 1;')
        ..close();

      expect((await current.readAssignments(42))?.single.id, _assignment.id);
      await current.close();
      current = createCurrent();
      await current.writeQuestionnaire(
        userId: 42,
        assignmentId: _assignment.id,
        questionnaire: _questionnaire,
      );
      expect(
        (await current.readQuestionnaire(
          userId: 42,
          assignmentId: 7,
          formId: 5,
          versionId: 12,
        ))?.title,
        _questionnaire.title,
      );
    },
  );
}
