import 'dart:io';

import 'package:cmrg_data_collect/data/cached_offline_database_provider.dart';
import 'package:cmrg_data_collect/data/drift_interview_draft_store.dart';
import 'package:cmrg_data_collect/data/drift_offline_media_outbox_store.dart';
import 'package:cmrg_data_collect/data/drift_submission_outbox_store.dart';
import 'package:cmrg_data_collect/data/drift_submitted_interview_archive_store.dart';
import 'package:cmrg_data_collect/data/interview_draft_store.dart';
import 'package:cmrg_data_collect/data/offline_database.dart';
import 'package:cmrg_data_collect/data/submission_outbox.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory directory;
  late CachedOfflineDatabaseProvider databaseProvider;
  late DriftSubmissionOutboxStore outbox;
  late DriftSubmittedInterviewArchiveStore archive;
  late DriftOfflineMediaOutboxStore mediaOutbox;
  late DriftInterviewDraftStore drafts;

  const answers = <String, Object?>{
    'name': 'Ada',
    'details': {'age': 31, 'consent': true},
  };

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('cmrg-drift-outbox-');
    databaseProvider = CachedOfflineDatabaseProvider(
      (userId) => OfflineDatabase.open(
        path: '${directory.path}${Platform.pathSeparator}queue-$userId.db',
        keyHex: userId.toRadixString(16).padLeft(64, '0'),
      ),
    );
    outbox = DriftSubmissionOutboxStore(databaseProvider.call);
    archive = DriftSubmittedInterviewArchiveStore(databaseProvider.call);
    mediaOutbox = DriftOfflineMediaOutboxStore(databaseProvider.call);
    drafts = DriftInterviewDraftStore(databaseProvider.call);
  });

  Future<QueuedSubmission> enqueue({
    int userId = 42,
    Map<String, Object?> submissionAnswers = answers,
    double? latitude,
    double? longitude,
    double? gpsAccuracy,
    DateTime? gpsCapturedAt,
    DateTime? startedAt,
    DateTime? finishedAt,
    DateTime? deviceSubmittedAt,
    int? elapsedDurationSeconds,
    int? activeDurationSeconds,
    List<InterviewTimingEvent> timingEvents = const [],
  }) => outbox.enqueue(
    userId: userId,
    assignmentId: 7,
    formId: 5,
    versionId: 12,
    instanceId: 'stable-instance-id',
    answers: submissionAnswers,
    durationSeconds: 30,
    startedAt: startedAt,
    finishedAt: finishedAt,
    deviceSubmittedAt: deviceSubmittedAt,
    elapsedDurationSeconds: elapsedDurationSeconds,
    activeDurationSeconds: activeDurationSeconds,
    timingEvents: timingEvents,
    latitude: latitude,
    longitude: longitude,
    gpsAccuracy: gpsAccuracy,
    gpsCapturedAt: gpsCapturedAt,
  );

  test('preserves one immutable payload for each instance ID', () async {
    final capturedAt = DateTime.utc(2026, 11, 18, 12);
    final first = await enqueue(
      latitude: 6.5244,
      longitude: 3.3792,
      gpsAccuracy: 8.5,
      gpsCapturedAt: capturedAt,
    );
    final duplicate = await enqueue(
      latitude: 6.5244,
      longitude: 3.3792,
      gpsAccuracy: 8.5,
      gpsCapturedAt: capturedAt,
    );

    expect(duplicate.instanceId, first.instanceId);
    expect(duplicate.latitude, 6.5244);
    expect(duplicate.gpsCapturedAt, capturedAt);
    expect(duplicate.answers, answers);
    final pending = await outbox.pendingForUser(42);
    expect(pending, hasLength(1));
    expect(pending.single.longitude, 3.3792);
    expect(pending.single.gpsAccuracy, 8.5);
    expect(pending.single.gpsCapturedAt, capturedAt);
    await expectLater(enqueue(latitude: 6.5244), throwsArgumentError);
    await expectLater(
      enqueue(submissionAnswers: const {'name': 'Changed'}),
      throwsA(isA<StateError>()),
    );
  });

  test(
    'preserves timing metadata across queue reload and duplicate enqueue',
    () async {
      final startedAt = DateTime.utc(2026, 11, 20, 12);
      final finishedAt = startedAt.add(const Duration(minutes: 4));
      final event = InterviewTimingEvent(
        eventId: '0123456789abcdef',
        eventType: 'interview_paused',
        occurredAt: startedAt.add(const Duration(minutes: 1)),
      );
      final queued = await enqueue(
        startedAt: startedAt,
        finishedAt: finishedAt,
        deviceSubmittedAt: finishedAt,
        elapsedDurationSeconds: 240,
        activeDurationSeconds: 180,
        timingEvents: [event],
      );

      final restored = (await outbox.pendingForUser(42)).single;
      expect(restored.startedAt, startedAt);
      expect(restored.finishedAt, finishedAt);
      expect(restored.deviceSubmittedAt, finishedAt);
      expect(restored.elapsedDurationSeconds, 240);
      expect(restored.activeDurationSeconds, 180);
      expect(restored.timingEvents.single.eventId, event.eventId);

      final duplicate = await enqueue(
        startedAt: startedAt,
        finishedAt: finishedAt,
        deviceSubmittedAt: finishedAt,
        elapsedDurationSeconds: 240,
        activeDurationSeconds: 180,
        timingEvents: [event],
      );
      expect(duplicate.instanceId, queued.instanceId);
      expect(duplicate.timingEvents.single.eventId, event.eventId);
    },
  );

  test(
    'separates retryable failures from submissions needing attention',
    () async {
      final submission = await enqueue();
      await outbox.recordAttempt(submission);
      await outbox.recordFailure(
        submission,
        message: 'Network unavailable',
        needsAttention: false,
      );

      expect(await outbox.pendingForUser(42), hasLength(1));
      expect(await outbox.needsAttentionCount(42), 0);

      await outbox.recordFailure(
        submission,
        message: 'Assignment is no longer active',
        needsAttention: true,
      );
      expect(await outbox.pendingForUser(42), isEmpty);
      expect(await outbox.needsAttentionCount(42), 1);
      final attention = await outbox.needsAttentionForUser(42);
      expect(attention.single.lastError, 'Assignment is no longer active');

      await outbox.retryNeedsAttention(attention.single);

      expect((await outbox.pendingForUser(42)).single.answers, answers);
      expect(await outbox.needsAttentionCount(42), 0);
    },
  );

  test(
    'server acknowledgement atomically removes the queue item and draft',
    () async {
      const key = InterviewDraftKey(
        userId: 42,
        assignmentId: 7,
        formId: 5,
        versionId: 12,
      );
      await drafts.write(
        key,
        InterviewDraft(
          formId: 5,
          versionId: 12,
          assignmentId: 7,
          instanceId: 'stable-instance-id',
          startedAt: DateTime.utc(2026),
          answers: answers,
        ),
      );
      await mediaOutbox.enqueue(
        userId: 42,
        instanceId: 'stable-instance-id',
        mediaKey: 'offline-photo-1',
        questionName: 'respondent_photo',
        fileName: 'respondent.jpg',
        contentType: 'image/jpeg',
        bytes: [1, 2, 3],
      );
      await mediaOutbox.saveRecordingChunk(
        userId: 42,
        instanceId: 'stable-instance-id',
        questionName: 'interview_audio',
        chunkIndex: 0,
        bytes: [4, 5],
      );
      final submission = await enqueue();
      expect(await drafts.read(key), isNull);

      await outbox.complete(submission);

      expect(await outbox.pendingForUser(42), isEmpty);
      expect(
        await mediaOutbox.forSubmission(
          userId: 42,
          instanceId: 'stable-instance-id',
        ),
        isEmpty,
      );
      expect(
        await mediaOutbox.readRecordingChunks(
          userId: 42,
          instanceId: 'stable-instance-id',
          questionName: 'interview_audio',
        ),
        isEmpty,
      );
      expect(await drafts.read(key), isNull);
    },
  );

  test('keeps server-accepted submissions in the local sent archive', () async {
    final submission = await enqueue();
    final media = await mediaOutbox.enqueue(
      userId: 42,
      instanceId: submission.instanceId,
      mediaKey: 'offline-photo-1',
      questionName: 'respondent_photo',
      fileName: 'respondent.jpg',
      contentType: 'image/jpeg',
      bytes: [1, 2, 3],
    );
    await archive.recordAccepted(
      submission,
      serverSubmissionId: 91,
      answers: const {
        'name': 'Ada',
        'photo': {'media_id': 4},
      },
      media: [media],
    );

    final archived = await archive.forUser(42);
    final archivedMedia = await archive.mediaForSubmission(
      userId: 42,
      instanceId: submission.instanceId,
    );

    expect(archived, hasLength(1));
    expect(archived.single.serverSubmissionId, 91);
    expect(archived.single.instanceId, submission.instanceId);
    expect(archived.single.answers, {
      'name': 'Ada',
      'photo': {'media_id': 4},
    });
    expect(archivedMedia, hasLength(1));
    expect(archivedMedia.single.fileName, 'respondent.jpg');
    expect(archivedMedia.single.bytes, [1, 2, 3]);
    await outbox.complete(submission);
    expect(
      await mediaOutbox.forSubmission(
        userId: 42,
        instanceId: submission.instanceId,
      ),
      isEmpty,
    );
    expect(
      (await archive.mediaForSubmission(
        userId: 42,
        instanceId: submission.instanceId,
      )).single.bytes,
      [1, 2, 3],
    );
    expect(await archive.forUser(19), isEmpty);
  });

  test('keeps submissions isolated by account', () async {
    await enqueue();
    expect(await outbox.pendingForUser(19), isEmpty);
    expect((await enqueue(userId: 19)).userId, 19);
    expect(await outbox.pendingForUser(42), hasLength(1));
    expect(await outbox.pendingForUser(19), hasLength(1));
  });

  tearDown(() async {
    await databaseProvider.close();
    await directory.delete(recursive: true);
  });
}
