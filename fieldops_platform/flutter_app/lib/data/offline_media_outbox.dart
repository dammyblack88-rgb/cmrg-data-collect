import 'dart:typed_data';

class QueuedOfflineMedia {
  const QueuedOfflineMedia({
    required this.userId,
    required this.instanceId,
    required this.mediaKey,
    required this.questionName,
    required this.fileName,
    required this.contentType,
    required this.bytes,
    required this.sha256,
    required this.createdAt,
    required this.attemptCount,
    this.serverMediaId,
    this.lastError,
  });

  final int userId;
  final String instanceId;
  final String mediaKey;
  final String questionName;
  final String fileName;
  final String contentType;
  final Uint8List bytes;
  final String sha256;
  final int? serverMediaId;
  final DateTime createdAt;
  final int attemptCount;
  final String? lastError;
}

class QueuedOfflineMediaStatus {
  const QueuedOfflineMediaStatus({
    required this.mediaKey,
    required this.questionName,
    required this.serverMediaId,
    required this.attemptCount,
    required this.lastError,
  });

  final String mediaKey;
  final String questionName;
  final int? serverMediaId;
  final int attemptCount;
  final String? lastError;
}

abstract interface class OfflineMediaOutboxStore {
  Future<QueuedOfflineMedia> enqueue({
    required int userId,
    required String instanceId,
    required String mediaKey,
    required String questionName,
    required String fileName,
    required String contentType,
    required List<int> bytes,
  });

  Future<List<QueuedOfflineMedia>> forSubmission({
    required int userId,
    required String instanceId,
  });

  Future<QueuedOfflineMedia?> mediaByKey({
    required int userId,
    required String mediaKey,
  });

  Future<List<QueuedOfflineMediaStatus>> statusForSubmission({
    required int userId,
    required String instanceId,
  });

  Future<void> recordAttempt(QueuedOfflineMedia media);

  Future<void> recordFailure(
    QueuedOfflineMedia media, {
    required String message,
  });

  Future<void> markUploaded(
    QueuedOfflineMedia media, {
    required int serverMediaId,
  });

  Future<void> deleteMedia({required int userId, required String mediaKey});

  Future<void> saveRecordingChunk({
    required int userId,
    required String instanceId,
    required String questionName,
    required int chunkIndex,
    required List<int> bytes,
  });

  Future<List<Uint8List>> readRecordingChunks({
    required int userId,
    required String instanceId,
    required String questionName,
  });

  Future<void> deleteRecordingChunks({
    required int userId,
    required String instanceId,
    required String questionName,
  });

  Future<void> deleteForSubmission({
    required int userId,
    required String instanceId,
  });
}
