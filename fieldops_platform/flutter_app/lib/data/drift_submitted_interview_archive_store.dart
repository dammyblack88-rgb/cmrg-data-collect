import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import 'drift_offline_collection_store.dart';
import 'offline_database.dart';
import 'offline_media_outbox.dart';
import 'submission_outbox.dart';
import 'submitted_interview_archive.dart';

class DriftSubmittedInterviewArchiveStore
    implements SubmittedInterviewArchiveStore {
  DriftSubmittedInterviewArchiveStore(this._databaseProvider);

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
  Future<void> recordAccepted(
    QueuedSubmission submission, {
    required int serverSubmissionId,
    required Map<String, Object?> answers,
    required List<QueuedOfflineMedia> media,
  }) async {
    if (serverSubmissionId <= 0) {
      throw ArgumentError.value(
        serverSubmissionId,
        'serverSubmissionId',
        'Must be a positive ID.',
      );
    }
    for (final item in media) {
      if (item.userId != submission.userId ||
          item.instanceId != submission.instanceId ||
          item.mediaKey.isEmpty ||
          item.questionName.trim().isEmpty ||
          item.fileName.trim().isEmpty ||
          item.fileName.contains('/') ||
          item.fileName.contains(r'\') ||
          item.bytes.isEmpty ||
          sha256.convert(item.bytes).toString() != item.sha256) {
        throw const FormatException(
          'A submission attachment is invalid and cannot be archived.',
        );
      }
    }
    final database = await _databaseForUser(submission.userId);
    final acknowledgedAt = DateTime.now().toUtc();
    await database.transaction(() async {
      await database
          .into(database.cachedSubmittedInterviews)
          .insertOnConflictUpdate(
            CachedSubmittedInterviewsCompanion.insert(
              userId: submission.userId,
              instanceId: submission.instanceId,
              serverSubmissionId: serverSubmissionId,
              assignmentId: submission.assignmentId,
              formId: submission.formId,
              versionId: submission.versionId,
              answers: jsonEncode(answers),
              acknowledgedAt: acknowledgedAt.toIso8601String(),
            ),
          );
      await (database.delete(database.cachedSubmittedInterviewMedia)..where(
            (table) =>
                table.userId.equals(submission.userId) &
                table.instanceId.equals(submission.instanceId),
          ))
          .go();
      for (final item in media) {
        await database
            .into(database.cachedSubmittedInterviewMedia)
            .insert(
              CachedSubmittedInterviewMediaCompanion.insert(
                userId: item.userId,
                instanceId: item.instanceId,
                mediaKey: item.mediaKey,
                questionName: item.questionName,
                fileName: item.fileName,
                contentType: item.contentType,
                bytes: item.bytes,
                sha256: item.sha256,
                createdAt: acknowledgedAt.toIso8601String(),
              ),
            );
      }
    });
  }

  @override
  Future<List<ArchivedSubmission>> forUser(int userId) async {
    final database = await _databaseForUser(userId);
    final rows =
        await (database.select(database.cachedSubmittedInterviews)
              ..where((table) => table.userId.equals(userId))
              ..orderBy([
                (table) => OrderingTerm(
                  expression: table.acknowledgedAt,
                  mode: OrderingMode.desc,
                ),
              ]))
            .get();
    return rows
        .map((row) {
          final decoded = jsonDecode(row.answers);
          final acknowledgedAt = DateTime.tryParse(row.acknowledgedAt);
          if (decoded is! Map<String, dynamic> ||
              acknowledgedAt == null ||
              row.serverSubmissionId <= 0) {
            throw const FormatException(
              'A saved sent-form archive entry is invalid.',
            );
          }
          return ArchivedSubmission(
            userId: row.userId,
            serverSubmissionId: row.serverSubmissionId,
            assignmentId: row.assignmentId,
            formId: row.formId,
            versionId: row.versionId,
            instanceId: row.instanceId,
            answers: Map<String, Object?>.from(decoded),
            acknowledgedAt: acknowledgedAt,
          );
        })
        .toList(growable: false);
  }

  @override
  Future<List<QueuedOfflineMedia>> mediaForSubmission({
    required int userId,
    required String instanceId,
  }) async {
    final database = await _databaseForUser(userId);
    final rows =
        await (database.select(database.cachedSubmittedInterviewMedia)
              ..where(
                (table) =>
                    table.userId.equals(userId) &
                    table.instanceId.equals(instanceId),
              )
              ..orderBy([(table) => OrderingTerm.asc(table.createdAt)]))
            .get();
    return rows
        .map((row) {
          final createdAt = DateTime.tryParse(row.createdAt);
          if (createdAt == null ||
              row.mediaKey.isEmpty ||
              row.fileName.isEmpty ||
              row.fileName.contains('/') ||
              row.fileName.contains(r'\') ||
              row.bytes.isEmpty ||
              sha256.convert(row.bytes).toString() != row.sha256) {
            throw const FormatException(
              'A sent-form attachment is invalid or corrupted.',
            );
          }
          return QueuedOfflineMedia(
            userId: row.userId,
            instanceId: row.instanceId,
            mediaKey: row.mediaKey,
            questionName: row.questionName,
            fileName: row.fileName,
            contentType: row.contentType,
            bytes: row.bytes,
            sha256: row.sha256,
            createdAt: createdAt,
            attemptCount: 0,
          );
        })
        .toList(growable: false);
  }
}
