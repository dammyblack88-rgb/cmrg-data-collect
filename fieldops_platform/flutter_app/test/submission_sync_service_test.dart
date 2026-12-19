import 'dart:async';
import 'dart:typed_data';

import 'package:cmrg_data_collect/data/cmrg_api.dart';
import 'package:cmrg_data_collect/data/interview_draft_store.dart';
import 'package:cmrg_data_collect/data/offline_media_outbox.dart';
import 'package:cmrg_data_collect/data/submission_outbox.dart';
import 'package:cmrg_data_collect/data/submission_sync_service.dart';
import 'package:cmrg_data_collect/data/submitted_interview_archive.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryOutbox implements SubmissionOutboxStore {
  final Map<String, QueuedSubmission> records = {};
  Completer<void>? nextReadGate;

  @override
  Future<QueuedSubmission> enqueue({
    required int userId,
    required int assignmentId,
    required int formId,
    required int versionId,
    required String instanceId,
    required Map<String, Object?> answers,
    required int durationSeconds,
    DateTime? startedAt,
    DateTime? finishedAt,
    DateTime? deviceSubmittedAt,
    int? elapsedDurationSeconds,
    int? activeDurationSeconds,
    List<InterviewTimingEvent> timingEvents = const [],
    double? latitude,
    double? longitude,
    double? gpsAccuracy,
    DateTime? gpsCapturedAt,
  }) async {
    final submission = QueuedSubmission(
      userId: userId,
      assignmentId: assignmentId,
      formId: formId,
      versionId: versionId,
      instanceId: instanceId,
      answers: answers,
      durationSeconds: durationSeconds,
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
      createdAt: DateTime.utc(2026),
      attemptCount: 0,
      needsAttention: false,
    );
    records[instanceId] = submission;
    return submission;
  }

  @override
  Future<List<QueuedSubmission>> pendingForUser(int userId) async {
    final pending = records.values
        .where((item) => item.userId == userId && !item.needsAttention)
        .toList();
    final gate = nextReadGate;
    nextReadGate = null;
    if (gate != null) await gate.future;
    return pending;
  }

  @override
  Future<List<QueuedSubmission>> needsAttentionForUser(int userId) async =>
      records.values
          .where((item) => item.userId == userId && item.needsAttention)
          .toList();

  @override
  Future<int> needsAttentionCount(int userId) async => records.values
      .where((item) => item.userId == userId && item.needsAttention)
      .length;

  @override
  Future<void> recordAttempt(QueuedSubmission submission) async {
    records[submission.instanceId] = QueuedSubmission(
      userId: submission.userId,
      assignmentId: submission.assignmentId,
      formId: submission.formId,
      versionId: submission.versionId,
      instanceId: submission.instanceId,
      answers: submission.answers,
      durationSeconds: submission.durationSeconds,
      latitude: submission.latitude,
      longitude: submission.longitude,
      gpsAccuracy: submission.gpsAccuracy,
      gpsCapturedAt: submission.gpsCapturedAt,
      createdAt: submission.createdAt,
      attemptCount: submission.attemptCount + 1,
      needsAttention: false,
    );
  }

  @override
  Future<void> recordFailure(
    QueuedSubmission submission, {
    required String message,
    required bool needsAttention,
  }) async {
    records[submission.instanceId] = QueuedSubmission(
      userId: submission.userId,
      assignmentId: submission.assignmentId,
      formId: submission.formId,
      versionId: submission.versionId,
      instanceId: submission.instanceId,
      answers: submission.answers,
      durationSeconds: submission.durationSeconds,
      latitude: submission.latitude,
      longitude: submission.longitude,
      gpsAccuracy: submission.gpsAccuracy,
      gpsCapturedAt: submission.gpsCapturedAt,
      createdAt: submission.createdAt,
      attemptCount: submission.attemptCount + 1,
      needsAttention: needsAttention,
      lastError: message,
    );
  }

  @override
  Future<void> retryNeedsAttention(QueuedSubmission submission) async {
    records[submission.instanceId] = QueuedSubmission(
      userId: submission.userId,
      assignmentId: submission.assignmentId,
      formId: submission.formId,
      versionId: submission.versionId,
      instanceId: submission.instanceId,
      answers: submission.answers,
      durationSeconds: submission.durationSeconds,
      latitude: submission.latitude,
      longitude: submission.longitude,
      gpsAccuracy: submission.gpsAccuracy,
      gpsCapturedAt: submission.gpsCapturedAt,
      createdAt: submission.createdAt,
      attemptCount: submission.attemptCount,
      needsAttention: false,
    );
  }

  @override
  Future<void> complete(QueuedSubmission submission) async {
    records.remove(submission.instanceId);
  }
}

class _MemorySubmittedArchive implements SubmittedInterviewArchiveStore {
  final List<ArchivedSubmission> records = [];
  final List<QueuedOfflineMedia> mediaRecords = [];

  @override
  Future<void> recordAccepted(
    QueuedSubmission submission, {
    required int serverSubmissionId,
    required Map<String, Object?> answers,
    required List<QueuedOfflineMedia> media,
  }) async {
    mediaRecords.addAll(media);
    records.add(
      ArchivedSubmission(
        userId: submission.userId,
        serverSubmissionId: serverSubmissionId,
        assignmentId: submission.assignmentId,
        formId: submission.formId,
        versionId: submission.versionId,
        instanceId: submission.instanceId,
        answers: answers,
        acknowledgedAt: DateTime.utc(2026),
      ),
    );
  }

  @override
  Future<List<ArchivedSubmission>> forUser(int userId) async =>
      records.where((record) => record.userId == userId).toList();

  @override
  Future<List<QueuedOfflineMedia>> mediaForSubmission({
    required int userId,
    required String instanceId,
  }) async => mediaRecords
      .where(
        (media) => media.userId == userId && media.instanceId == instanceId,
      )
      .toList();
}

class _TokenStore implements TokenStore {
  @override
  Future<void> clear() async {}

  @override
  Future<String?> read() async => null;

  @override
  Future<void> write(String token) async {}
}

class _TestApi extends CmrgApi {
  _TestApi(this.submit, {this.upload})
    : super(baseUri: null, tokenStore: _TokenStore());

  final Future<Map<String, dynamic>> Function(
    int formId,
    int versionId,
    String instanceId,
    Map<String, Object?> answers,
    int durationSeconds,
  )
  submit;
  final Future<MediaUploadReceipt> Function({
    required String uploadKey,
    required String fileName,
    required String contentType,
    required List<int> bytes,
  })?
  upload;
  double? receivedLatitude;
  double? receivedLongitude;
  double? receivedGpsAccuracy;
  DateTime? receivedGpsCapturedAt;
  int? receivedAssignmentId;

  @override
  Future<Map<String, dynamic>> submitQuestionnaire({
    required int formId,
    required int versionId,
    int? assignmentId,
    required String instanceId,
    required Map<String, Object?> answers,
    required int durationSeconds,
    DateTime? startedAt,
    DateTime? finishedAt,
    DateTime? deviceSubmittedAt,
    int? elapsedDurationSeconds,
    int? activeDurationSeconds,
    int? pauseCount,
    List<InterviewTimingEvent> timingEvents = const [],
    double? latitude,
    double? longitude,
    double? gpsAccuracy,
    DateTime? gpsCapturedAt,
  }) {
    receivedAssignmentId = assignmentId;
    receivedLatitude = latitude;
    receivedLongitude = longitude;
    receivedGpsAccuracy = gpsAccuracy;
    receivedGpsCapturedAt = gpsCapturedAt;
    return submit(formId, versionId, instanceId, answers, durationSeconds);
  }

  @override
  Future<MediaUploadReceipt> uploadMedia({
    required String uploadKey,
    required String fileName,
    required String contentType,
    required List<int> bytes,
  }) {
    final handler = upload;
    if (handler == null) {
      return super.uploadMedia(
        uploadKey: uploadKey,
        fileName: fileName,
        contentType: contentType,
        bytes: bytes,
      );
    }
    return handler(
      uploadKey: uploadKey,
      fileName: fileName,
      contentType: contentType,
      bytes: bytes,
    );
  }
}

class _MemoryMediaOutbox implements OfflineMediaOutboxStore {
  final Map<String, QueuedOfflineMedia> records = {};
  final Map<String, List<Uint8List>> recordingChunks = {};

  @override
  Future<QueuedOfflineMedia> enqueue({
    required int userId,
    required String instanceId,
    required String mediaKey,
    required String questionName,
    required String fileName,
    required String contentType,
    required List<int> bytes,
  }) async {
    final record = QueuedOfflineMedia(
      userId: userId,
      instanceId: instanceId,
      mediaKey: mediaKey,
      questionName: questionName,
      fileName: fileName,
      contentType: contentType,
      bytes: Uint8List.fromList(bytes),
      sha256:
          '039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a1a2011cfb81',
      createdAt: DateTime.utc(2026),
      attemptCount: 0,
    );
    records[mediaKey] = record;
    return record;
  }

  @override
  Future<List<QueuedOfflineMedia>> forSubmission({
    required int userId,
    required String instanceId,
  }) async => records.values
      .where(
        (record) => record.userId == userId && record.instanceId == instanceId,
      )
      .toList();

  @override
  Future<QueuedOfflineMedia?> mediaByKey({
    required int userId,
    required String mediaKey,
  }) async {
    final media = records[mediaKey];
    return media?.userId == userId ? media : null;
  }

  @override
  Future<List<QueuedOfflineMediaStatus>> statusForSubmission({
    required int userId,
    required String instanceId,
  }) async => records.values
      .where(
        (record) => record.userId == userId && record.instanceId == instanceId,
      )
      .map(
        (record) => QueuedOfflineMediaStatus(
          mediaKey: record.mediaKey,
          questionName: record.questionName,
          serverMediaId: record.serverMediaId,
          attemptCount: record.attemptCount,
          lastError: record.lastError,
        ),
      )
      .toList();

  @override
  Future<void> recordAttempt(QueuedOfflineMedia media) async {
    records[media.mediaKey] = _copy(
      media,
      attemptCount: media.attemptCount + 1,
    );
  }

  @override
  Future<void> recordFailure(
    QueuedOfflineMedia media, {
    required String message,
  }) async {
    records[media.mediaKey] = _copy(media, lastError: message);
  }

  @override
  Future<void> markUploaded(
    QueuedOfflineMedia media, {
    required int serverMediaId,
  }) async {
    records[media.mediaKey] = _copy(media, serverMediaId: serverMediaId);
  }

  @override
  Future<void> deleteForSubmission({
    required int userId,
    required String instanceId,
  }) async {
    records.removeWhere(
      (key, media) => media.userId == userId && media.instanceId == instanceId,
    );
  }

  @override
  Future<void> deleteMedia({
    required int userId,
    required String mediaKey,
  }) async {
    records.remove(mediaKey);
  }

  String _recordingKey(int userId, String instanceId, String questionName) =>
      '$userId:$instanceId:$questionName';

  @override
  Future<void> saveRecordingChunk({
    required int userId,
    required String instanceId,
    required String questionName,
    required int chunkIndex,
    required List<int> bytes,
  }) async {
    final chunks = recordingChunks.putIfAbsent(
      _recordingKey(userId, instanceId, questionName),
      () => [],
    );
    if (chunkIndex == chunks.length) {
      chunks.add(Uint8List.fromList(bytes));
    } else {
      chunks[chunkIndex] = Uint8List.fromList(bytes);
    }
  }

  @override
  Future<List<Uint8List>> readRecordingChunks({
    required int userId,
    required String instanceId,
    required String questionName,
  }) async =>
      recordingChunks[_recordingKey(userId, instanceId, questionName)] ??
      const [];

  @override
  Future<void> deleteRecordingChunks({
    required int userId,
    required String instanceId,
    required String questionName,
  }) async {
    recordingChunks.remove(_recordingKey(userId, instanceId, questionName));
  }

  QueuedOfflineMedia _copy(
    QueuedOfflineMedia media, {
    int? serverMediaId,
    int? attemptCount,
    String? lastError,
  }) => QueuedOfflineMedia(
    userId: media.userId,
    instanceId: media.instanceId,
    mediaKey: media.mediaKey,
    questionName: media.questionName,
    fileName: media.fileName,
    contentType: media.contentType,
    bytes: media.bytes,
    sha256: media.sha256,
    serverMediaId: serverMediaId ?? media.serverMediaId,
    createdAt: media.createdAt,
    attemptCount: attemptCount ?? media.attemptCount,
    lastError: lastError,
  );
}

void main() {
  final submission = QueuedSubmission(
    userId: 42,
    assignmentId: 7,
    formId: 5,
    versionId: 12,
    instanceId: 'stable-instance-id',
    answers: {'name': 'Ada'},
    durationSeconds: 30,
    latitude: 6.5244,
    longitude: 3.3792,
    gpsAccuracy: 8.5,
    gpsCapturedAt: DateTime.utc(2026, 11, 18, 12),
    createdAt: DateTime.utc(2026),
    attemptCount: 0,
    needsAttention: false,
  );

  test(
    'sends the exact queued snapshot and removes it after acknowledgement',
    () async {
      final store = _MemoryOutbox()
        ..records[submission.instanceId] = submission;
      final archive = _MemorySubmittedArchive();
      final api = _TestApi((
        formId,
        versionId,
        instanceId,
        answers,
        duration,
      ) async {
        expect(formId, submission.formId);
        expect(versionId, submission.versionId);
        expect(instanceId, submission.instanceId);
        expect(answers, submission.answers);
        expect(duration, submission.durationSeconds);
        return {'id': 99};
      });

      final result = await SubmissionSyncService(
        store: store,
        api: api,
        archiveStore: archive,
      ).synchronize(42);

      expect(result.acceptedReceipts, {submission.instanceId: 99});
      expect(result.pendingCount, 0);
      expect(store.records, isEmpty);
      expect(archive.records.single.serverSubmissionId, 99);
      expect(archive.records.single.answers, submission.answers);
      expect(api.receivedLatitude, submission.latitude);
      expect(api.receivedLongitude, submission.longitude);
      expect(api.receivedGpsAccuracy, submission.gpsAccuracy);
      expect(api.receivedGpsCapturedAt, submission.gpsCapturedAt);
      expect(api.receivedAssignmentId, submission.assignmentId);
    },
  );

  test(
    'retains transport failures for safe retry with the same instance ID',
    () async {
      final store = _MemoryOutbox()
        ..records[submission.instanceId] = submission;
      final api = _TestApi((formId, versionId, instanceId, answers, duration) {
        throw const ApiException(
          'Network unavailable',
          isConnectivityFailure: true,
        );
      });

      final result = await SubmissionSyncService(
        store: store,
        api: api,
      ).synchronize(42);

      expect(result.pendingCount, 1);
      expect(result.needsAttentionCount, 0);
      expect(
        store.records[submission.instanceId]?.instanceId,
        submission.instanceId,
      );
    },
  );

  test('uploads media before replacing its offline answer reference', () async {
    final mediaSubmission = QueuedSubmission(
      userId: submission.userId,
      assignmentId: submission.assignmentId,
      formId: submission.formId,
      versionId: submission.versionId,
      instanceId: submission.instanceId,
      answers: const {
        'evidence': {'offline_media_id': 'offline-photo-1'},
      },
      durationSeconds: submission.durationSeconds,
      createdAt: submission.createdAt,
      attemptCount: 0,
      needsAttention: false,
    );
    final store = _MemoryOutbox()
      ..records[submission.instanceId] = mediaSubmission;
    final mediaOutbox = _MemoryMediaOutbox();
    await mediaOutbox.enqueue(
      userId: submission.userId,
      instanceId: submission.instanceId,
      mediaKey: 'offline-photo-1',
      questionName: 'evidence',
      fileName: 'evidence.jpg',
      contentType: 'image/jpeg',
      bytes: [1, 2, 3],
    );
    final events = <String>[];
    final archive = _MemorySubmittedArchive();
    final api = _TestApi(
      (formId, versionId, instanceId, answers, duration) async {
        events.add('submission');
        expect(answers, {
          'evidence': {'media_id': 123},
        });
        return {'id': 101};
      },
      upload:
          ({
            required String uploadKey,
            required String fileName,
            required String contentType,
            required List<int> bytes,
          }) async {
            events.add('upload');
            expect(uploadKey, 'offline-photo-1');
            expect(fileName, 'evidence.jpg');
            return const MediaUploadReceipt(
              id: 123,
              name: 'evidence.jpg',
              contentType: 'image/jpeg',
              sizeBytes: 3,
              sha256: '039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a1a2011cfb81',
            );
          },
    );

    final result = await SubmissionSyncService(
      store: store,
      api: api,
      mediaOutbox: mediaOutbox,
      archiveStore: archive,
    ).synchronize(42);

    expect(events, ['upload', 'submission']);
    expect(result.acceptedReceipts, {submission.instanceId: 101});
    expect(store.records, isEmpty);
    expect(mediaOutbox.records['offline-photo-1']?.serverMediaId, 123);
    expect(archive.mediaRecords.single.mediaKey, 'offline-photo-1');
    expect(archive.mediaRecords.single.bytes, [1, 2, 3]);
  });

  test(
    'keeps media queued after an interrupted upload and retries safely',
    () async {
      final mediaSubmission = QueuedSubmission(
        userId: submission.userId,
        assignmentId: submission.assignmentId,
        formId: submission.formId,
        versionId: submission.versionId,
        instanceId: submission.instanceId,
        answers: const {
          'evidence': {'offline_media_id': 'offline-photo-1'},
        },
        durationSeconds: submission.durationSeconds,
        createdAt: submission.createdAt,
        attemptCount: 0,
        needsAttention: false,
      );
      final store = _MemoryOutbox()
        ..records[submission.instanceId] = mediaSubmission;
      final mediaOutbox = _MemoryMediaOutbox();
      await mediaOutbox.enqueue(
        userId: submission.userId,
        instanceId: submission.instanceId,
        mediaKey: 'offline-photo-1',
        questionName: 'evidence',
        fileName: 'evidence.jpg',
        contentType: 'image/jpeg',
        bytes: [1, 2, 3],
      );
      var uploads = 0;
      final api = _TestApi(
        (formId, versionId, instanceId, answers, duration) async => {'id': 102},
        upload:
            ({
              required String uploadKey,
              required String fileName,
              required String contentType,
              required List<int> bytes,
            }) async {
              uploads++;
              if (uploads == 1) {
                throw const ApiException(
                  'Network unavailable',
                  isConnectivityFailure: true,
                );
              }
              return const MediaUploadReceipt(
                id: 124,
                name: 'evidence.jpg',
                contentType: 'image/jpeg',
                sizeBytes: 3,
                sha256: '039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a1a2011cfb81',
              );
            },
      );
      final service = SubmissionSyncService(
        store: store,
        api: api,
        mediaOutbox: mediaOutbox,
      );

      final firstAttempt = await service.synchronize(42);
      expect(firstAttempt.pendingCount, 1);
      expect(mediaOutbox.records['offline-photo-1']?.serverMediaId, isNull);
      expect(
        mediaOutbox.records['offline-photo-1']?.lastError,
        'Network unavailable',
      );

      final retry = await service.synchronize(42);
      expect(retry.acceptedReceipts, {submission.instanceId: 102});
      expect(uploads, 2);
    },
  );

  test(
    'moves authorization and validation failures to needs-attention state',
    () async {
      final store = _MemoryOutbox()
        ..records[submission.instanceId] = submission;
      final api = _TestApi((formId, versionId, instanceId, answers, duration) {
        throw const ApiException('Assignment is inactive', statusCode: 403);
      });

      final result = await SubmissionSyncService(
        store: store,
        api: api,
      ).synchronize(42);

      expect(result.pendingCount, 0);
      expect(result.needsAttentionCount, 1);
      expect(result.needsAttentionInstances, {submission.instanceId});
      expect(
        result.failuresByInstance[submission.instanceId],
        'Assignment is inactive',
      );
    },
  );

  test(
    'a queue added during an in-flight empty sync gets a follow-up pass',
    () async {
      final store = _MemoryOutbox();
      final gate = store.nextReadGate = Completer<void>();
      var sends = 0;
      final api = _TestApi((
        formId,
        versionId,
        instanceId,
        answers,
        duration,
      ) async {
        sends++;
        return {'id': 100};
      });
      final service = SubmissionSyncService(store: store, api: api);

      final initialSync = service.synchronize(42);
      await Future<void>.delayed(Duration.zero);
      await store.enqueue(
        userId: submission.userId,
        assignmentId: submission.assignmentId,
        formId: submission.formId,
        versionId: submission.versionId,
        instanceId: submission.instanceId,
        answers: submission.answers,
        durationSeconds: submission.durationSeconds,
      );
      gate.complete();
      final followUp = service.synchronize(42);
      final results = await Future.wait([initialSync, followUp]);

      expect(sends, 1);
      expect(results.last.acceptedReceipts, {submission.instanceId: 100});
      expect(store.records, isEmpty);
    },
  );
}
