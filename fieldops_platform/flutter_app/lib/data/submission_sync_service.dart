import 'dart:async';

import 'cmrg_api.dart';
import 'offline_media_outbox.dart';
import 'submission_outbox.dart';
import 'submitted_interview_archive.dart';

class SubmissionSyncResult {
  const SubmissionSyncResult({
    required this.acceptedReceipts,
    required this.failuresByInstance,
    required this.needsAttentionInstances,
    required this.pendingCount,
    required this.needsAttentionCount,
  });

  final Map<String, int> acceptedReceipts;
  final Map<String, String> failuresByInstance;
  final Set<String> needsAttentionInstances;
  final int pendingCount;
  final int needsAttentionCount;
}

class SubmissionSyncService {
  SubmissionSyncService({
    required this.store,
    required this.api,
    this.mediaOutbox,
    this.archiveStore,
  });

  final SubmissionOutboxStore store;
  final CmrgApi api;
  final OfflineMediaOutboxStore? mediaOutbox;
  final SubmittedInterviewArchiveStore? archiveStore;
  final Map<int, Future<SubmissionSyncResult>> _synchronizations = {};

  Future<SubmissionSyncResult> synchronize(int userId) {
    final previous = _synchronizations[userId];
    late final Future<SubmissionSyncResult> synchronization;
    synchronization = previous == null
        ? _synchronize(userId)
        : previous.then(
            (previousResult) async =>
                _mergeResults(previousResult, await _synchronize(userId)),
            onError: (Object error, StackTrace stackTrace) =>
                _synchronize(userId),
          );
    _synchronizations[userId] = synchronization;
    unawaited(
      synchronization.then<void>(
        (_) {
          if (identical(_synchronizations[userId], synchronization)) {
            _synchronizations.remove(userId);
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          if (identical(_synchronizations[userId], synchronization)) {
            _synchronizations.remove(userId);
          }
        },
      ),
    );
    return synchronization;
  }

  SubmissionSyncResult _mergeResults(
    SubmissionSyncResult previous,
    SubmissionSyncResult latest,
  ) {
    final accepted = {...previous.acceptedReceipts, ...latest.acceptedReceipts};
    final failures = {
      ...previous.failuresByInstance,
      ...latest.failuresByInstance,
    }..removeWhere((instanceId, _) => accepted.containsKey(instanceId));
    final needsAttention = {
      ...previous.needsAttentionInstances,
      ...latest.needsAttentionInstances,
    }..removeAll(accepted.keys);
    return SubmissionSyncResult(
      acceptedReceipts: accepted,
      failuresByInstance: failures,
      needsAttentionInstances: needsAttention,
      pendingCount: latest.pendingCount,
      needsAttentionCount: latest.needsAttentionCount,
    );
  }

  Future<SubmissionSyncResult> _synchronize(int userId) async {
    final pending = await store.pendingForUser(userId);
    final acceptedReceipts = <String, int>{};
    final failuresByInstance = <String, String>{};
    final needsAttentionInstances = <String>{};

    for (final submission in pending) {
      await store.recordAttempt(submission);
      try {
        final answers = await _answersWithUploadedMedia(submission);
        final receipt = await api.submitQuestionnaire(
          formId: submission.formId,
          versionId: submission.versionId,
          assignmentId: submission.assignmentId,
          instanceId: submission.instanceId,
          answers: answers,
          durationSeconds: submission.durationSeconds,
          startedAt: submission.startedAt,
          finishedAt: submission.finishedAt,
          deviceSubmittedAt: submission.deviceSubmittedAt,
          elapsedDurationSeconds: submission.elapsedDurationSeconds,
          activeDurationSeconds: submission.activeDurationSeconds,
          pauseCount: submission.timingEvents
              .where(
                (event) => const {
                  'interview_paused',
                  'app_backgrounded',
                }.contains(event.eventType),
              )
              .length,
          timingEvents: submission.timingEvents,
          latitude: submission.latitude,
          longitude: submission.longitude,
          gpsAccuracy: submission.gpsAccuracy,
          gpsCapturedAt: submission.gpsCapturedAt,
        );
        final serverSubmissionId = receipt['id'] as int;
        final archive = archiveStore;
        if (archive != null) {
          final localMediaKeys = <String>{};
          _collectLocalMediaKeys(submission.answers, localMediaKeys);
          var mediaRecords = const <QueuedOfflineMedia>[];
          if (localMediaKeys.isNotEmpty) {
            final outbox = mediaOutbox;
            if (outbox == null) {
              throw const ApiException(
                'Secure media storage is unavailable for the accepted submission archive.',
                statusCode: 422,
              );
            }
            mediaRecords = await outbox.forSubmission(
              userId: submission.userId,
              instanceId: submission.instanceId,
            );
          }
          final mediaByKey = {
            for (final media in mediaRecords) media.mediaKey: media,
          };
          if (localMediaKeys.any((key) => !mediaByKey.containsKey(key))) {
            throw const ApiException(
              'The accepted submission is missing local media required for its encrypted archive.',
              statusCode: 409,
            );
          }
          await archive.recordAccepted(
            submission,
            serverSubmissionId: serverSubmissionId,
            answers: answers,
            media: [for (final key in localMediaKeys) mediaByKey[key]!],
          );
        }
        acceptedReceipts[submission.instanceId] = serverSubmissionId;
        await store.complete(submission);
      } on ApiException catch (error) {
        final statusCode = error.statusCode;
        final isPermanentFailure =
            !error.isConnectivityFailure &&
            statusCode != null &&
            statusCode >= 400 &&
            statusCode < 500 &&
            statusCode != 408 &&
            statusCode != 429;
        failuresByInstance[submission.instanceId] = error.message;
        if (isPermanentFailure) {
          needsAttentionInstances.add(submission.instanceId);
        }
        await store.recordFailure(
          submission,
          message: error.message,
          needsAttention: isPermanentFailure,
        );
      }
    }

    final remaining = await store.pendingForUser(userId);
    return SubmissionSyncResult(
      acceptedReceipts: acceptedReceipts,
      failuresByInstance: failuresByInstance,
      needsAttentionInstances: needsAttentionInstances,
      pendingCount: remaining.length,
      needsAttentionCount: await store.needsAttentionCount(userId),
    );
  }

  Future<Map<String, Object?>> _answersWithUploadedMedia(
    QueuedSubmission submission,
  ) async {
    final localMediaKeys = <String>{};
    _collectLocalMediaKeys(submission.answers, localMediaKeys);
    if (localMediaKeys.isEmpty) return submission.answers;

    final outbox = mediaOutbox;
    if (outbox == null) {
      throw const ApiException(
        'This interview references offline media, but secure media storage is unavailable.',
        statusCode: 422,
      );
    }
    final mediaRecords = await outbox.forSubmission(
      userId: submission.userId,
      instanceId: submission.instanceId,
    );
    final recordsByKey = {
      for (final media in mediaRecords) media.mediaKey: media,
    };
    if (localMediaKeys.any((key) => !recordsByKey.containsKey(key))) {
      throw const ApiException(
        'The queued interview and its offline media do not match. Keep the device data and contact support.',
        statusCode: 409,
      );
    }

    for (final key in localMediaKeys) {
      var media = recordsByKey[key]!;
      if (media.serverMediaId != null) continue;
      await outbox.recordAttempt(media);
      try {
        final receipt = await api.uploadMedia(
          uploadKey: media.mediaKey,
          fileName: media.fileName,
          contentType: media.contentType,
          bytes: media.bytes,
        );
        if (receipt.sha256 != media.sha256 ||
            receipt.sizeBytes != media.bytes.length) {
          throw const ApiException(
            'The uploaded media does not match the encrypted offline copy.',
            statusCode: 409,
          );
        }
        await outbox.markUploaded(media, serverMediaId: receipt.id);
        media = QueuedOfflineMedia(
          userId: media.userId,
          instanceId: media.instanceId,
          mediaKey: media.mediaKey,
          questionName: media.questionName,
          fileName: media.fileName,
          contentType: media.contentType,
          bytes: media.bytes,
          sha256: media.sha256,
          serverMediaId: receipt.id,
          createdAt: media.createdAt,
          attemptCount: media.attemptCount + 1,
        );
        recordsByKey[key] = media;
      } on ApiException catch (error) {
        await outbox.recordFailure(media, message: error.message);
        rethrow;
      }
    }

    return _replaceLocalMediaReferences(submission.answers, recordsByKey);
  }

  void _collectLocalMediaKeys(Object? value, Set<String> keys) {
    if (value is Map) {
      final mediaKey = value['offline_media_id'];
      if (mediaKey != null) {
        if (mediaKey is! String ||
            !RegExp(r'^[A-Za-z0-9._:-]{1,100}$').hasMatch(mediaKey)) {
          throw const ApiException(
            'The queued interview contains an invalid offline media reference.',
            statusCode: 422,
          );
        }
        keys.add(mediaKey);
      } else {
        for (final nested in value.values) {
          _collectLocalMediaKeys(nested, keys);
        }
      }
    } else if (value is List) {
      for (final nested in value) {
        _collectLocalMediaKeys(nested, keys);
      }
    }
  }

  Map<String, Object?> _replaceLocalMediaReferences(
    Map<String, Object?> answers,
    Map<String, QueuedOfflineMedia> mediaByKey,
  ) {
    final replaced = _replaceValue(answers, mediaByKey);
    if (replaced is! Map<String, Object?>) {
      throw const FormatException('The queued interview answers are invalid.');
    }
    return replaced;
  }

  Object? _replaceValue(
    Object? value,
    Map<String, QueuedOfflineMedia> mediaByKey,
  ) {
    if (value is Map) {
      final mediaKey = value['offline_media_id'];
      if (mediaKey is String) {
        final mediaId = mediaByKey[mediaKey]?.serverMediaId;
        if (mediaId == null) {
          throw const ApiException(
            'Offline media was not confirmed by the server before submission.',
            statusCode: 409,
          );
        }
        final result = <String, Object?>{
          for (final entry in value.entries)
            if (entry.key is String && entry.key != 'offline_media_id')
              entry.key as String: entry.value,
          'media_id': mediaId,
        };
        return result;
      }
      return {
        for (final entry in value.entries)
          if (entry.key is String)
            entry.key as String: _replaceValue(entry.value, mediaByKey),
      };
    }
    if (value is List) {
      return value
          .map((item) => _replaceValue(item, mediaByKey))
          .toList(growable: false);
    }
    return value;
  }
}
