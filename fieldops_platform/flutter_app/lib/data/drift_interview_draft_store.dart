import 'dart:convert';

import 'package:drift/drift.dart';

import 'drift_offline_collection_store.dart';
import 'interview_draft_store.dart';
import 'offline_database.dart';

class DriftInterviewDraftStore implements InterviewDraftStore {
  DriftInterviewDraftStore(this._databaseProvider);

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
  Future<InterviewDraft?> read(InterviewDraftKey key) async {
    final database = await _databaseForUser(key.userId);
    final row =
        await (database.select(database.cachedInterviewDrafts)..where(
              (table) =>
                  table.userId.equals(key.userId) &
                  table.assignmentId.equals(key.assignmentId) &
                  table.formId.equals(key.formId) &
                  table.versionId.equals(key.versionId),
            ))
            .getSingleOrNull();
    if (row == null) return null;

    final draft = InterviewDraft.fromJson(jsonDecode(row.payload));
    if (draft.formId != key.formId ||
        draft.versionId != key.versionId ||
        draft.assignmentId != key.assignmentId) {
      throw const FormatException(
        'The saved interview draft does not match this assignment.',
      );
    }
    return draft;
  }

  @override
  Future<void> write(InterviewDraftKey key, InterviewDraft draft) async {
    if (draft.formId != key.formId ||
        draft.versionId != key.versionId ||
        draft.assignmentId != key.assignmentId) {
      throw ArgumentError(
        'Interview draft identifiers do not match the storage key.',
      );
    }
    final database = await _databaseForUser(key.userId);
    await database
        .into(database.cachedInterviewDrafts)
        .insertOnConflictUpdate(
          CachedInterviewDraftsCompanion.insert(
            userId: key.userId,
            assignmentId: key.assignmentId,
            formId: key.formId,
            versionId: key.versionId,
            payload: jsonEncode(draft.toJson()),
          ),
        );
  }

  @override
  Future<void> delete(InterviewDraftKey key) async {
    final database = await _databaseForUser(key.userId);
    await (database.delete(database.cachedInterviewDrafts)..where(
          (table) =>
              table.userId.equals(key.userId) &
              table.assignmentId.equals(key.assignmentId) &
              table.formId.equals(key.formId) &
              table.versionId.equals(key.versionId),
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

class MigratingInterviewDraftStore implements InterviewDraftStore {
  const MigratingInterviewDraftStore({
    required this.current,
    required this.legacy,
  });

  final InterviewDraftStore current;
  final InterviewDraftStore legacy;

  @override
  Future<InterviewDraft?> read(InterviewDraftKey key) async {
    final cached = await current.read(key);
    if (cached != null) return cached;

    final legacyDraft = await legacy.read(key);
    if (legacyDraft == null) return null;
    await current.write(key, legacyDraft);
    await legacy.delete(key);
    return legacyDraft;
  }

  @override
  Future<void> write(InterviewDraftKey key, InterviewDraft draft) async {
    await current.write(key, draft);
    await legacy.delete(key);
  }

  @override
  Future<void> delete(InterviewDraftKey key) async {
    await current.delete(key);
    await legacy.delete(key);
  }
}
