import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'models.dart';

abstract interface class OfflineCollectionStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureCollectionStorage implements OfflineCollectionStorage {
  FlutterSecureCollectionStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

abstract interface class OfflineCollectionStore {
  Future<List<Assignment>?> readAssignments(int userId);
  Future<void> writeAssignments(int userId, List<Assignment> assignments);
  Future<void> deleteAssignments(int userId);
  Future<QuestionnaireVersion?> readQuestionnaire({
    required int userId,
    required int assignmentId,
    required int formId,
    required int versionId,
  });
  Future<void> writeQuestionnaire({
    required int userId,
    required int assignmentId,
    required QuestionnaireVersion questionnaire,
  });
  Future<void> deleteQuestionnaire({
    required int userId,
    required int assignmentId,
    required int formId,
    required int versionId,
  });
}

class SecureOfflineCollectionStore implements OfflineCollectionStore {
  SecureOfflineCollectionStore({OfflineCollectionStorage? storage})
    : _storage = storage ?? FlutterSecureCollectionStorage();

  final OfflineCollectionStorage _storage;

  String _assignmentsKey(int userId) => 'cmrg_assignments_v1_u$userId';

  String _questionnaireKey({
    required int userId,
    required int assignmentId,
    required int formId,
    required int versionId,
  }) => 'cmrg_form_v1_u${userId}_a${assignmentId}_f${formId}_v$versionId';

  @override
  Future<List<Assignment>?> readAssignments(int userId) async {
    final value = await _storage.read(_assignmentsKey(userId));
    if (value == null) return null;
    final decoded = jsonDecode(value);
    if (decoded is! List) {
      throw const FormatException('The saved assignment list is invalid.');
    }
    final assignments = decoded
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
    return assignments;
  }

  @override
  Future<void> writeAssignments(
    int userId,
    List<Assignment> assignments,
  ) async {
    if (assignments.any((assignment) => assignment.enumeratorId != userId)) {
      throw ArgumentError(
        'Offline assignment data must belong to the authenticated enumerator.',
      );
    }
    await _storage.write(
      _assignmentsKey(userId),
      jsonEncode(assignments.map((assignment) => assignment.toJson()).toList()),
    );
  }

  @override
  Future<void> deleteAssignments(int userId) =>
      _storage.delete(_assignmentsKey(userId));

  @override
  Future<QuestionnaireVersion?> readQuestionnaire({
    required int userId,
    required int assignmentId,
    required int formId,
    required int versionId,
  }) async {
    final value = await _storage.read(
      _questionnaireKey(
        userId: userId,
        assignmentId: assignmentId,
        formId: formId,
        versionId: versionId,
      ),
    );
    if (value == null) return null;
    final decoded = jsonDecode(value);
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
    await _storage.write(
      _questionnaireKey(
        userId: userId,
        assignmentId: assignmentId,
        formId: questionnaire.id,
        versionId: questionnaire.versionId,
      ),
      jsonEncode(questionnaire.toJson()),
    );
  }

  @override
  Future<void> deleteQuestionnaire({
    required int userId,
    required int assignmentId,
    required int formId,
    required int versionId,
  }) => _storage.delete(
    _questionnaireKey(
      userId: userId,
      assignmentId: assignmentId,
      formId: formId,
      versionId: versionId,
    ),
  );
}
