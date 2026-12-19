import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import 'drift_offline_collection_store.dart';
import 'offline_database.dart';
import 'offline_media_outbox.dart';
import 'audio_capture.dart';

const maxOfflineMediaBytes = 50 * 1024 * 1024;
const allowedOfflineMediaTypes = {
  'image/jpeg',
  'image/png',
  'image/webp',
  'audio/mpeg',
  'audio/mp4',
  'audio/x-m4a',
  'audio/aac',
  'audio/ogg',
  'audio/wav',
  'audio/x-wav',
  'audio/webm',
  'video/mp4',
  'video/webm',
  'video/quicktime',
  'application/pdf',
};

class DriftOfflineMediaOutboxStore implements OfflineMediaOutboxStore {
  DriftOfflineMediaOutboxStore(this._databaseProvider);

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

  QueuedOfflineMedia _fromRow(CachedOfflineMediaData row) {
    final createdAt = DateTime.tryParse(row.createdAt);
    final digest = sha256.convert(row.bytes).toString();
    if (createdAt == null ||
        row.attemptCount < 0 ||
        row.serverMediaId != null && row.serverMediaId! <= 0 ||
        digest != row.sha256) {
      throw const FormatException('The queued media record is invalid.');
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
      serverMediaId: row.serverMediaId,
      createdAt: createdAt,
      attemptCount: row.attemptCount,
      lastError: row.lastError,
    );
  }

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
    final safeName = fileName.trim();
    if (userId <= 0 ||
        instanceId.length < 8 ||
        !RegExp(r'^[A-Za-z0-9._:-]{1,100}$').hasMatch(mediaKey) ||
        questionName.trim().isEmpty ||
        safeName.isEmpty ||
        safeName.contains('/') ||
        safeName.contains(r'\') ||
        safeName == '.' ||
        safeName == '..' ||
        !allowedOfflineMediaTypes.contains(contentType.toLowerCase()) ||
        bytes.isEmpty ||
        bytes.length > maxOfflineMediaBytes) {
      throw ArgumentError('Offline media metadata or size is invalid.');
    }

    final mediaBytes = Uint8List.fromList(bytes);
    final digest = sha256.convert(mediaBytes).toString();
    final database = await _databaseForUser(userId);
    return database.transaction(() async {
      final existing =
          await (database.select(database.cachedOfflineMedia)..where(
                (table) =>
                    table.userId.equals(userId) &
                    table.mediaKey.equals(mediaKey),
              ))
              .getSingleOrNull();
      if (existing != null) {
        if (existing.instanceId != instanceId ||
            existing.questionName != questionName ||
            existing.fileName != safeName ||
            existing.contentType != contentType.toLowerCase() ||
            existing.sha256 != digest ||
            existing.bytes.length != mediaBytes.length) {
          throw StateError(
            'This offline media key is already associated with different content.',
          );
        }
        return _fromRow(existing);
      }

      final createdAt = DateTime.now().toUtc();
      await database
          .into(database.cachedOfflineMedia)
          .insert(
            CachedOfflineMediaCompanion.insert(
              userId: userId,
              instanceId: instanceId,
              mediaKey: mediaKey,
              questionName: questionName,
              fileName: safeName,
              contentType: contentType.toLowerCase(),
              bytes: mediaBytes,
              sha256: digest,
              createdAt: createdAt.toIso8601String(),
            ),
          );
      return QueuedOfflineMedia(
        userId: userId,
        instanceId: instanceId,
        mediaKey: mediaKey,
        questionName: questionName,
        fileName: safeName,
        contentType: contentType.toLowerCase(),
        bytes: mediaBytes,
        sha256: digest,
        createdAt: createdAt,
        attemptCount: 0,
      );
    });
  }

  @override
  Future<List<QueuedOfflineMedia>> forSubmission({
    required int userId,
    required String instanceId,
  }) async {
    final database = await _databaseForUser(userId);
    final rows =
        await (database.select(database.cachedOfflineMedia)
              ..where(
                (table) =>
                    table.userId.equals(userId) &
                    table.instanceId.equals(instanceId),
              )
              ..orderBy([(table) => OrderingTerm.asc(table.createdAt)]))
            .get();
    return rows.map(_fromRow).toList(growable: false);
  }

  @override
  Future<QueuedOfflineMedia?> mediaByKey({
    required int userId,
    required String mediaKey,
  }) async {
    final database = await _databaseForUser(userId);
    final row =
        await (database.select(database.cachedOfflineMedia)..where(
              (table) =>
                  table.userId.equals(userId) & table.mediaKey.equals(mediaKey),
            ))
            .getSingleOrNull();
    return row == null ? null : _fromRow(row);
  }

  @override
  Future<List<QueuedOfflineMediaStatus>> statusForSubmission({
    required int userId,
    required String instanceId,
  }) async {
    final database = await _databaseForUser(userId);
    final table = database.cachedOfflineMedia;
    final query = database.selectOnly(table)
      ..addColumns([
        table.mediaKey,
        table.questionName,
        table.serverMediaId,
        table.attemptCount,
        table.lastError,
      ])
      ..where(table.userId.equals(userId) & table.instanceId.equals(instanceId))
      ..orderBy([OrderingTerm.asc(table.createdAt)]);
    final rows = await query.get();
    return rows
        .map(
          (row) => QueuedOfflineMediaStatus(
            mediaKey: row.read(table.mediaKey)!,
            questionName: row.read(table.questionName)!,
            serverMediaId: row.read(table.serverMediaId),
            attemptCount: row.read(table.attemptCount)!,
            lastError: row.read(table.lastError),
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> recordAttempt(QueuedOfflineMedia media) async {
    final database = await _databaseForUser(media.userId);
    await (database.update(database.cachedOfflineMedia)..where(
          (table) =>
              table.userId.equals(media.userId) &
              table.mediaKey.equals(media.mediaKey) &
              table.serverMediaId.isNull(),
        ))
        .write(
          CachedOfflineMediaCompanion(
            attemptCount: Value(media.attemptCount + 1),
            lastError: const Value(null),
          ),
        );
  }

  @override
  Future<void> recordFailure(
    QueuedOfflineMedia media, {
    required String message,
  }) async {
    final database = await _databaseForUser(media.userId);
    final storedMessage = message.length <= 300
        ? message
        : message.substring(0, 300);
    await (database.update(database.cachedOfflineMedia)..where(
          (table) =>
              table.userId.equals(media.userId) &
              table.mediaKey.equals(media.mediaKey) &
              table.serverMediaId.isNull(),
        ))
        .write(CachedOfflineMediaCompanion(lastError: Value(storedMessage)));
  }

  @override
  Future<void> markUploaded(
    QueuedOfflineMedia media, {
    required int serverMediaId,
  }) async {
    if (serverMediaId <= 0) {
      throw ArgumentError.value(
        serverMediaId,
        'serverMediaId',
        'Must be a positive ID.',
      );
    }
    final database = await _databaseForUser(media.userId);
    await (database.update(database.cachedOfflineMedia)..where(
          (table) =>
              table.userId.equals(media.userId) &
              table.mediaKey.equals(media.mediaKey) &
              table.serverMediaId.isNull(),
        ))
        .write(
          CachedOfflineMediaCompanion(
            serverMediaId: Value(serverMediaId),
            lastError: const Value(null),
          ),
        );
  }

  @override
  Future<void> deleteMedia({
    required int userId,
    required String mediaKey,
  }) async {
    final database = await _databaseForUser(userId);
    await (database.delete(database.cachedOfflineMedia)..where(
          (table) =>
              table.userId.equals(userId) & table.mediaKey.equals(mediaKey),
        ))
        .go();
  }

  @override
  Future<void> saveRecordingChunk({
    required int userId,
    required String instanceId,
    required String questionName,
    required int chunkIndex,
    required List<int> bytes,
  }) async {
    if (userId <= 0 ||
        instanceId.length < 8 ||
        questionName.trim().isEmpty ||
        chunkIndex < 0 ||
        bytes.isEmpty ||
        bytes.length > 128 * 1024) {
      throw ArgumentError('Audio recording chunk metadata or size is invalid.');
    }
    final database = await _databaseForUser(userId);
    await database.transaction(() async {
      final existing =
          await (database.select(database.cachedAudioRecordingChunks)..where(
                (table) =>
                    table.userId.equals(userId) &
                    table.instanceId.equals(instanceId) &
                    table.questionName.equals(questionName) &
                    table.chunkIndex.equals(chunkIndex),
              ))
              .getSingleOrNull();
      if (existing != null) {
        if (existing.bytes.length != bytes.length) {
          throw StateError('An audio chunk index cannot be reused.');
        }
        for (var index = 0; index < bytes.length; index++) {
          if (existing.bytes[index] != bytes[index]) {
            throw StateError('An audio chunk index cannot be reused.');
          }
        }
        return;
      }

      final stats = await database
          .customSelect(
            'SELECT COUNT(*) AS chunk_count, '
            'COALESCE(MAX(chunk_index), -1) AS last_chunk, '
            'COALESCE(SUM(length(bytes)), 0) AS total_bytes '
            'FROM cached_audio_recording_chunks '
            'WHERE user_id = ? AND instance_id = ? AND question_name = ?',
            variables: [
              Variable.withInt(userId),
              Variable.withString(instanceId),
              Variable.withString(questionName),
            ],
          )
          .getSingle();
      final chunkCount = stats.read<int>('chunk_count');
      final lastChunk = stats.read<int>('last_chunk');
      final totalBytes = stats.read<int>('total_bytes');
      if (chunkIndex != chunkCount ||
          lastChunk != chunkCount - 1 ||
          totalBytes + bytes.length > maxAudioPayloadBytes) {
        throw ArgumentError(
          'Audio recording chunks must be sequential and stay below the recording limit.',
        );
      }

      await database
          .into(database.cachedAudioRecordingChunks)
          .insert(
            CachedAudioRecordingChunksCompanion.insert(
              userId: userId,
              instanceId: instanceId,
              questionName: questionName,
              chunkIndex: chunkIndex,
              bytes: Uint8List.fromList(bytes),
              updatedAt: DateTime.now().toUtc().toIso8601String(),
            ),
          );
    });
  }

  @override
  Future<List<Uint8List>> readRecordingChunks({
    required int userId,
    required String instanceId,
    required String questionName,
  }) async {
    final database = await _databaseForUser(userId);
    final rows =
        await (database.select(database.cachedAudioRecordingChunks)
              ..where(
                (table) =>
                    table.userId.equals(userId) &
                    table.instanceId.equals(instanceId) &
                    table.questionName.equals(questionName),
              )
              ..orderBy([(table) => OrderingTerm.asc(table.chunkIndex)]))
            .get();
    for (var index = 0; index < rows.length; index++) {
      if (rows[index].chunkIndex != index || rows[index].bytes.isEmpty) {
        throw const FormatException(
          'The saved audio recording is incomplete or invalid.',
        );
      }
    }
    return rows.map((row) => Uint8List.fromList(row.bytes)).toList();
  }

  @override
  Future<void> deleteRecordingChunks({
    required int userId,
    required String instanceId,
    required String questionName,
  }) async {
    final database = await _databaseForUser(userId);
    await (database.delete(database.cachedAudioRecordingChunks)..where(
          (table) =>
              table.userId.equals(userId) &
              table.instanceId.equals(instanceId) &
              table.questionName.equals(questionName),
        ))
        .go();
  }

  @override
  Future<void> deleteForSubmission({
    required int userId,
    required String instanceId,
  }) async {
    final database = await _databaseForUser(userId);
    await (database.delete(database.cachedOfflineMedia)..where(
          (table) =>
              table.userId.equals(userId) & table.instanceId.equals(instanceId),
        ))
        .go();
    await (database.delete(database.cachedAudioRecordingChunks)..where(
          (table) =>
              table.userId.equals(userId) & table.instanceId.equals(instanceId),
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
