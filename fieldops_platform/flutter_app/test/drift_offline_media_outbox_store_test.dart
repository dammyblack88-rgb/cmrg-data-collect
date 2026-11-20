import 'dart:io';

import 'package:cmrg_data_collect/data/cached_offline_database_provider.dart';
import 'package:cmrg_data_collect/data/drift_offline_media_outbox_store.dart';
import 'package:cmrg_data_collect/data/drift_submission_outbox_store.dart';
import 'package:cmrg_data_collect/data/offline_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Directory directory;
  late CachedOfflineDatabaseProvider databaseProvider;
  late DriftOfflineMediaOutboxStore mediaOutbox;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('cmrg-media-outbox-');
    databaseProvider = CachedOfflineDatabaseProvider(
      (userId) => OfflineDatabase.open(
        path: '${directory.path}${Platform.pathSeparator}media-$userId.db',
        keyHex: userId.toRadixString(16).padLeft(64, '0'),
      ),
    );
    mediaOutbox = DriftOfflineMediaOutboxStore(databaseProvider.call);
  });

  test(
    'persists encrypted queue metadata and bytes across store recreation',
    () async {
      final queued = await mediaOutbox.enqueue(
        userId: 42,
        instanceId: 'stable-instance-id',
        mediaKey: 'offline-photo-1',
        questionName: 'respondent_photo',
        fileName: 'respondent.jpg',
        contentType: 'image/jpeg',
        bytes: [1, 2, 3],
      );

      expect(
        queued.sha256,
        '039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a1a2011cfb81',
      );
      expect(queued.bytes, [1, 2, 3]);
      expect(
        (await mediaOutbox.mediaByKey(
          userId: 42,
          mediaKey: 'offline-photo-1',
        ))?.bytes,
        [1, 2, 3],
      );
      expect(
        (await mediaOutbox.forSubmission(
          userId: 42,
          instanceId: 'stable-instance-id',
        )).single.mediaKey,
        'offline-photo-1',
      );

      await databaseProvider.close();
      databaseProvider = CachedOfflineDatabaseProvider(
        (userId) => OfflineDatabase.open(
          path: '${directory.path}${Platform.pathSeparator}media-$userId.db',
          keyHex: userId.toRadixString(16).padLeft(64, '0'),
        ),
      );
      mediaOutbox = DriftOfflineMediaOutboxStore(databaseProvider.call);

      final restored = (await mediaOutbox.forSubmission(
        userId: 42,
        instanceId: 'stable-instance-id',
      )).single;
      expect(restored.bytes, [1, 2, 3]);
      expect(restored.sha256, queued.sha256);
    },
  );

  test(
    'scopes media by account and rejects upload-key reuse for changed data',
    () async {
      await mediaOutbox.enqueue(
        userId: 42,
        instanceId: 'stable-instance-id',
        mediaKey: 'shared-local-key',
        questionName: 'recording',
        fileName: 'interview.wav',
        contentType: 'audio/wav',
        bytes: [1, 2, 3],
      );

      expect(
        await mediaOutbox.forSubmission(
          userId: 19,
          instanceId: 'stable-instance-id',
        ),
        isEmpty,
      );
      await expectLater(
        mediaOutbox.enqueue(
          userId: 42,
          instanceId: 'stable-instance-id',
          mediaKey: 'shared-local-key',
          questionName: 'recording',
          fileName: 'interview.wav',
          contentType: 'audio/wav',
          bytes: [3, 2, 1],
        ),
        throwsA(isA<StateError>()),
      );
    },
  );

  test('removes only the selected attachment from an interview', () async {
    for (final mediaKey in ['photo-one', 'photo-two']) {
      await mediaOutbox.enqueue(
        userId: 42,
        instanceId: 'stable-instance-id',
        mediaKey: mediaKey,
        questionName: mediaKey,
        fileName: '$mediaKey.jpg',
        contentType: 'image/jpeg',
        bytes: [1, 2, 3],
      );
    }

    await mediaOutbox.deleteMedia(userId: 42, mediaKey: 'photo-one');

    final remaining = await mediaOutbox.forSubmission(
      userId: 42,
      instanceId: 'stable-instance-id',
    );
    expect(remaining.map((media) => media.mediaKey), ['photo-two']);
  });

  test(
    'persists resumable audio chunks in order and scopes them per account',
    () async {
      await mediaOutbox.saveRecordingChunk(
        userId: 42,
        instanceId: 'stable-instance-id',
        questionName: 'interview_audio',
        chunkIndex: 0,
        bytes: [1, 2],
      );
      await mediaOutbox.saveRecordingChunk(
        userId: 42,
        instanceId: 'stable-instance-id',
        questionName: 'interview_audio',
        chunkIndex: 1,
        bytes: [3, 4],
      );
      await mediaOutbox.saveRecordingChunk(
        userId: 19,
        instanceId: 'stable-instance-id',
        questionName: 'interview_audio',
        chunkIndex: 0,
        bytes: [9, 9],
      );

      await databaseProvider.close();
      databaseProvider = CachedOfflineDatabaseProvider(
        (userId) => OfflineDatabase.open(
          path: '${directory.path}${Platform.pathSeparator}media-$userId.db',
          keyHex: userId.toRadixString(16).padLeft(64, '0'),
        ),
      );
      mediaOutbox = DriftOfflineMediaOutboxStore(databaseProvider.call);

      expect(
        await mediaOutbox.readRecordingChunks(
          userId: 42,
          instanceId: 'stable-instance-id',
          questionName: 'interview_audio',
        ),
        [
          [1, 2],
          [3, 4],
        ],
      );
      expect(
        await mediaOutbox.readRecordingChunks(
          userId: 19,
          instanceId: 'stable-instance-id',
          questionName: 'interview_audio',
        ),
        [
          [9, 9],
        ],
      );

      await mediaOutbox.deleteRecordingChunks(
        userId: 42,
        instanceId: 'stable-instance-id',
        questionName: 'interview_audio',
      );
      expect(
        await mediaOutbox.readRecordingChunks(
          userId: 42,
          instanceId: 'stable-instance-id',
          questionName: 'interview_audio',
        ),
        isEmpty,
      );
      expect(
        await mediaOutbox.readRecordingChunks(
          userId: 19,
          instanceId: 'stable-instance-id',
          questionName: 'interview_audio',
        ),
        isNotEmpty,
      );
    },
  );

  test('audio chunks reject gaps and changed retries', () async {
    Future<void> save(int chunkIndex, List<int> bytes) =>
        mediaOutbox.saveRecordingChunk(
          userId: 42,
          instanceId: 'stable-instance-id',
          questionName: 'interview_audio',
          chunkIndex: chunkIndex,
          bytes: bytes,
        );

    await expectLater(save(1, [2]), throwsArgumentError);
    await save(0, [1]);
    await save(0, [1]);
    await expectLater(save(0, [9]), throwsA(isA<StateError>()));
    expect(
      await mediaOutbox.readRecordingChunks(
        userId: 42,
        instanceId: 'stable-instance-id',
        questionName: 'interview_audio',
      ),
      [
        [1],
      ],
    );
  });

  test(
    'reports queued media upload and retry status without exposing bytes',
    () async {
      final media = await mediaOutbox.enqueue(
        userId: 42,
        instanceId: 'stable-instance-id',
        mediaKey: 'audio-status-key',
        questionName: 'interview_audio',
        fileName: 'interview.aac',
        contentType: 'audio/aac',
        bytes: [1, 2, 3],
      );

      await mediaOutbox.recordAttempt(media);
      await mediaOutbox.recordFailure(media, message: 'Connection interrupted');
      final failed = (await mediaOutbox.statusForSubmission(
        userId: 42,
        instanceId: 'stable-instance-id',
      )).single;
      expect(failed.attemptCount, 1);
      expect(failed.lastError, 'Connection interrupted');

      await mediaOutbox.markUploaded(media, serverMediaId: 81);
      final uploaded = (await mediaOutbox.statusForSubmission(
        userId: 42,
        instanceId: 'stable-instance-id',
      )).single;
      expect(uploaded.serverMediaId, 81);
      expect(uploaded.mediaKey, 'audio-status-key');
    },
  );

  test(
    'does not queue invalid, empty, unsupported, or oversized media',
    () async {
      Future<void> queue({
        String mediaKey = 'valid-key',
        String fileName = 'photo.jpg',
        String contentType = 'image/jpeg',
        List<int> bytes = const [1],
      }) => mediaOutbox.enqueue(
        userId: 42,
        instanceId: 'stable-instance-id',
        mediaKey: mediaKey,
        questionName: 'photo',
        fileName: fileName,
        contentType: contentType,
        bytes: bytes,
      );

      await expectLater(queue(bytes: const []), throwsArgumentError);
      await expectLater(queue(contentType: 'text/plain'), throwsArgumentError);
      await expectLater(
        queue(fileName: r'..\private.jpg'),
        throwsArgumentError,
      );
      await expectLater(
        queue(bytes: List<int>.filled(maxOfflineMediaBytes + 1, 0)),
        throwsArgumentError,
      );
    },
  );

  test(
    'upgrades an existing encrypted v3 database for media queue storage',
    () async {
      final path = '${directory.path}${Platform.pathSeparator}media-v3.db';
      const keyHex =
          '000000000000000000000000000000000000000000000000000000000000002a';
      final legacyDatabase = sqlite3.open(path);
      legacyDatabase
        ..execute('PRAGMA key = "x\'$keyHex\'";')
        ..execute(
          'CREATE TABLE cached_assignment_lists ('
          'user_id INTEGER NOT NULL PRIMARY KEY, payload TEXT NOT NULL)',
        )
        ..execute(
          'CREATE TABLE cached_questionnaires ('
          'user_id INTEGER NOT NULL, assignment_id INTEGER NOT NULL, '
          'form_id INTEGER NOT NULL, version_id INTEGER NOT NULL, '
          'payload TEXT NOT NULL, '
          'PRIMARY KEY (user_id, assignment_id, form_id, version_id))',
        )
        ..execute(
          'CREATE TABLE cached_interview_drafts ('
          'user_id INTEGER NOT NULL, assignment_id INTEGER NOT NULL, '
          'form_id INTEGER NOT NULL, version_id INTEGER NOT NULL, '
          'payload TEXT NOT NULL, '
          'PRIMARY KEY (user_id, assignment_id, form_id, version_id))',
        )
        ..execute(
          'CREATE TABLE cached_submission_outbox ('
          'user_id INTEGER NOT NULL, instance_id TEXT NOT NULL, '
          'assignment_id INTEGER NOT NULL, form_id INTEGER NOT NULL, '
          'version_id INTEGER NOT NULL, payload TEXT NOT NULL, '
          "status TEXT NOT NULL DEFAULT 'pending', "
          'attempt_count INTEGER NOT NULL DEFAULT 0, last_error TEXT, '
          'created_at TEXT NOT NULL, PRIMARY KEY (user_id, instance_id))',
        )
        ..execute(
          'INSERT INTO cached_submission_outbox '
          '(user_id, instance_id, assignment_id, form_id, version_id, '
          'payload, status, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
          [
            42,
            'stable-instance-id',
            7,
            5,
            12,
            '{"form_id":5,"form_version_id":12,"instance_id":"stable-instance-id",'
                '"answers":{"name":"Ada"},"duration_seconds":30}',
            'pending',
            '2026-11-18T00:00:00.000Z',
          ],
        )
        ..execute('PRAGMA user_version = 3;')
        ..close();
      final provider = CachedOfflineDatabaseProvider(
        (_) => OfflineDatabase.open(path: path, keyHex: keyHex),
      );
      final migratedOutbox = DriftOfflineMediaOutboxStore(provider.call);
      final submissionOutbox = DriftSubmissionOutboxStore(provider.call);

      final queued = await migratedOutbox.enqueue(
        userId: 42,
        instanceId: 'stable-instance-id',
        mediaKey: 'offline-photo-2',
        questionName: 'evidence',
        fileName: 'evidence.jpg',
        contentType: 'image/jpeg',
        bytes: [4, 5, 6],
      );

      expect(queued.bytes, [4, 5, 6]);
      await migratedOutbox.saveRecordingChunk(
        userId: 42,
        instanceId: 'stable-instance-id',
        questionName: 'audio',
        chunkIndex: 0,
        bytes: [7, 8],
      );
      expect(
        await migratedOutbox.readRecordingChunks(
          userId: 42,
          instanceId: 'stable-instance-id',
          questionName: 'audio',
        ),
        [
          [7, 8],
        ],
      );
      final preservedSubmission = await submissionOutbox.pendingForUser(42);
      expect(preservedSubmission.single.instanceId, 'stable-instance-id');
      expect(preservedSubmission.single.answers, {'name': 'Ada'});
      await provider.close();
    },
  );

  tearDown(() async {
    await databaseProvider.close();
    await directory.delete(recursive: true);
  });
}
