import 'dart:convert';

import 'package:drift/drift.dart';

import 'models.dart';
import 'offline_collection_store.dart';
import 'offline_database.dart';

typedef OfflineDatabaseProvider = Future<OfflineDatabase> Function(int userId);

class DriftOfflineCollectionStore implements OfflineCollectionStore {
  DriftOfflineCollectionStore(this._databaseProvider);

  final OfflineDatabaseProvider _databaseProvider;
  final Map<int, Future<OfflineDatabase>> _databases = {};

  Future<OfflineDatabase> _databaseForUser(int userId) {
    if (userId <= 0) {
      throw ArgumentError.value(userId, 'userId', 'Must be a positive ID.');
    }

    final existing = _databases[userId];
    if (existing != null) return existing;

    late final Future<OfflineDatabase> opening;
    opening = Future<OfflineDatabase>.sync(() => _databaseProvider(userId))
        .then(
          (database) => database,
          onError: (Object error, StackTrace stackTrace) {
            _databases.remove(userId);
            Error.throwWithStackTrace(error, stackTrace);
          },
        );
    _databases[userId] = opening;
    return opening;
  }

  @override
  Future<List<Assignment>?> readAssignments(int userId) async {
    final database = await _databaseForUser(userId);
    final cachedProjectAssignments =
        await (database.select(database.cachedProjectEnumeratorAssignments)
              ..where((table) => table.userId.equals(userId))
              ..orderBy([(table) => OrderingTerm.asc(table.assignmentId)]))
            .get();
    if (cachedProjectAssignments.isNotEmpty) {
      return cachedProjectAssignments
          .map((row) {
            if (row.enumeratorId != userId) {
              throw const FormatException(
                'A saved project assignment belongs to another enumerator.',
              );
            }
            final decoded = jsonDecode(row.payload);
            if (decoded is! Map<String, dynamic>) {
              throw const FormatException('A saved assignment is invalid.');
            }
            final assignment = Assignment.fromJson(decoded);
            if (assignment.enumeratorId != userId ||
                assignment.id != row.assignmentId ||
                assignment.projectId != row.projectId ||
                assignment.formId != row.formId) {
              throw const FormatException(
                'A saved project assignment does not match its indexed record.',
              );
            }
            return assignment;
          })
          .toList(growable: false);
    }

    final row = await (database.select(
      database.cachedAssignmentLists,
    )..where((table) => table.userId.equals(userId))).getSingleOrNull();
    if (row == null) return null;

    final decoded = jsonDecode(row.payload);
    if (decoded is! List) {
      throw const FormatException('The saved assignment list is invalid.');
    }
    return decoded
        .map((item) {
          if (item is! Map<String, dynamic>) {
            throw const FormatException('A saved assignment is invalid.');
          }
          final assignment = Assignment.fromJson(item);
          if (assignment.enumeratorId != userId) {
            throw const FormatException(
              'A saved assignment does not belong to this enumerator.',
            );
          }
          return assignment;
        })
        .toList(growable: false);
  }

  @override
  Future<void> writeAssignments(
    int userId,
    List<Assignment> assignments,
  ) async {
    if (userId <= 0 ||
        assignments.any((assignment) => assignment.enumeratorId != userId)) {
      throw ArgumentError(
        'Offline assignment data must belong to the authenticated enumerator.',
      );
    }

    final database = await _databaseForUser(userId);
    await database.transaction(() async {
      await (database.delete(
        database.cachedProjectEnumeratorAssignments,
      )..where((table) => table.userId.equals(userId))).go();
      for (final assignment in assignments) {
        await database
            .into(database.cachedProjectEnumeratorAssignments)
            .insert(
              CachedProjectEnumeratorAssignmentsCompanion.insert(
                userId: userId,
                assignmentId: assignment.id,
                projectId: assignment.projectId,
                formId: assignment.formId,
                enumeratorId: assignment.enumeratorId,
                payload: jsonEncode(assignment.toJson()),
              ),
            );
      }
      await database
          .into(database.cachedAssignmentLists)
          .insertOnConflictUpdate(
            CachedAssignmentListsCompanion.insert(
              userId: Value(userId),
              payload: jsonEncode(
                assignments.map((assignment) => assignment.toJson()).toList(),
              ),
            ),
          );
    });
  }

  @override
  Future<void> deleteAssignments(int userId) async {
    final database = await _databaseForUser(userId);
    await database.transaction(() async {
      await (database.delete(
        database.cachedAssignmentLists,
      )..where((table) => table.userId.equals(userId))).go();
      await (database.delete(
        database.cachedProjectEnumeratorAssignments,
      )..where((table) => table.userId.equals(userId))).go();
    });
  }

  @override
  Future<QuestionnaireVersion?> readQuestionnaire({
    required int userId,
    required int assignmentId,
    required int formId,
    required int versionId,
  }) async {
    final database = await _databaseForUser(userId);
    final row =
        await (database.select(database.cachedQuestionnaires)..where(
              (table) =>
                  table.userId.equals(userId) &
                  table.assignmentId.equals(assignmentId) &
                  table.formId.equals(formId) &
                  table.versionId.equals(versionId),
            ))
            .getSingleOrNull();
    if (row == null) return null;

    final decoded = jsonDecode(row.payload);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('The saved questionnaire is invalid.');
    }
    final questionnaire = QuestionnaireVersion.fromJson(decoded);
    if (questionnaire.id != formId || questionnaire.versionId != versionId) {
      throw const FormatException(
        'The saved questionnaire does not match the pinned assignment version.',
      );
    }
    return questionnaire;
  }

  @override
  Future<void> writeQuestionnaire({
    required int userId,
    required int assignmentId,
    required QuestionnaireVersion questionnaire,
  }) async {
    if (userId <= 0 || assignmentId <= 0) {
      throw ArgumentError(
        'Offline questionnaire identifiers must be positive.',
      );
    }

    final database = await _databaseForUser(userId);
    await database
        .into(database.cachedQuestionnaires)
        .insertOnConflictUpdate(
          CachedQuestionnairesCompanion.insert(
            userId: userId,
            assignmentId: assignmentId,
            formId: questionnaire.id,
            versionId: questionnaire.versionId,
            payload: jsonEncode(questionnaire.toJson()),
          ),
        );
  }

  @override
  Future<void> deleteQuestionnaire({
    required int userId,
    required int assignmentId,
    required int formId,
    required int versionId,
  }) async {
    final database = await _databaseForUser(userId);
    await (database.delete(database.cachedQuestionnaires)..where(
          (table) =>
              table.userId.equals(userId) &
              table.assignmentId.equals(assignmentId) &
              table.formId.equals(formId) &
              table.versionId.equals(versionId),
        ))
        .go();
  }

  Future<void> close() async {
    final databases = _databases.values.toList(growable: false);
    _databases.clear();
    await Future.wait(
      databases.map((database) async => (await database).close()),
    );
  }
}

class MigratingOfflineCollectionStore implements OfflineCollectionStore {
  const MigratingOfflineCollectionStore({
    required this.current,
    required this.legacy,
  });

  final OfflineCollectionStore current;
  final OfflineCollectionStore legacy;

  @override
  Future<List<Assignment>?> readAssignments(int userId) async {
    final assignments = await current.readAssignments(userId);
    if (assignments != null) return assignments;

    final legacyAssignments = await legacy.readAssignments(userId);
    if (legacyAssignments == null) return null;
    await current.writeAssignments(userId, legacyAssignments);
    await legacy.deleteAssignments(userId);
    return legacyAssignments;
  }

  @override
  Future<void> writeAssignments(
    int userId,
    List<Assignment> assignments,
  ) async {
    await current.writeAssignments(userId, assignments);
    await legacy.deleteAssignments(userId);
  }

  @override
  Future<void> deleteAssignments(int userId) async {
    await current.deleteAssignments(userId);
    await legacy.deleteAssignments(userId);
  }

  @override
  Future<QuestionnaireVersion?> readQuestionnaire({
    required int userId,
    required int assignmentId,
    required int formId,
    required int versionId,
  }) async {
    final cached = await current.readQuestionnaire(
      userId: userId,
      assignmentId: assignmentId,
      formId: formId,
      versionId: versionId,
    );
    if (cached != null) return cached;

    final legacyQuestionnaire = await legacy.readQuestionnaire(
      userId: userId,
      assignmentId: assignmentId,
      formId: formId,
      versionId: versionId,
    );
    if (legacyQuestionnaire == null) return null;
    await current.writeQuestionnaire(
      userId: userId,
      assignmentId: assignmentId,
      questionnaire: legacyQuestionnaire,
    );
    await legacy.deleteQuestionnaire(
      userId: userId,
      assignmentId: assignmentId,
      formId: formId,
      versionId: versionId,
    );
    return legacyQuestionnaire;
  }

  @override
  Future<void> writeQuestionnaire({
    required int userId,
    required int assignmentId,
    required QuestionnaireVersion questionnaire,
  }) async {
    await current.writeQuestionnaire(
      userId: userId,
      assignmentId: assignmentId,
      questionnaire: questionnaire,
    );
    await legacy.deleteQuestionnaire(
      userId: userId,
      assignmentId: assignmentId,
      formId: questionnaire.id,
      versionId: questionnaire.versionId,
    );
  }

  @override
  Future<void> deleteQuestionnaire({
    required int userId,
    required int assignmentId,
    required int formId,
    required int versionId,
  }) async {
    await current.deleteQuestionnaire(
      userId: userId,
      assignmentId: assignmentId,
      formId: formId,
      versionId: versionId,
    );
    await legacy.deleteQuestionnaire(
      userId: userId,
      assignmentId: assignmentId,
      formId: formId,
      versionId: versionId,
    );
  }
}
