import 'cmrg_api.dart';
import 'identity_capture_outbox.dart';

class IdentityCaptureSyncResult {
  const IdentityCaptureSyncResult({
    required this.submittedCount,
    required this.pendingCount,
    required this.failures,
  });

  final int submittedCount;
  final int pendingCount;
  final List<String> failures;
}

class IdentityCaptureSyncService {
  const IdentityCaptureSyncService({required this.store, required this.api});

  final IdentityCaptureOutboxStore store;
  final CmrgApi api;

  Future<IdentityCaptureSyncResult> synchronize(int userId) async {
    final queued = await store.pendingForUser(userId);
    final failures = <String>[];
    var submittedCount = 0;
    for (final capture in queued) {
      try {
        await store.recordAttempt(
          userId: capture.userId,
          captureKey: capture.captureKey,
        );
        var mediaAssetId = capture.mediaAssetId;
        if (mediaAssetId == null) {
          final receipt = await api.uploadMedia(
            uploadKey: capture.captureKey,
            fileName: capture.fileName,
            contentType: capture.contentType,
            bytes: capture.bytes,
          );
          if (receipt.sha256 != capture.sha256) {
            throw const ApiException(
              'The uploaded selfie failed SHA-256 verification.',
              statusCode: 409,
            );
          }
          mediaAssetId = receipt.id;
          await store.markMediaUploaded(
            userId: capture.userId,
            captureKey: capture.captureKey,
            mediaAssetId: mediaAssetId,
          );
        }

        var verificationId = capture.verificationId;
        if (verificationId == null) {
          final record = await api.createIdentityVerification(
            assignmentId: capture.assignmentId,
            mediaAssetId: mediaAssetId,
            uploadKey: capture.captureKey,
            latitude: capture.latitude,
            longitude: capture.longitude,
            accuracy: capture.accuracy,
            capturedAt: capture.capturedAt,
            gpsCapturedAt: capture.gpsCapturedAt,
            challenge: capture.challenge,
            consentedAt: capture.consentedAt,
          );
          verificationId = record.id;
          await store.markVerificationCreated(
            userId: capture.userId,
            captureKey: capture.captureKey,
            verificationId: verificationId,
          );
        }
        await api.submitIdentityVerification(verificationId);
        await store.delete(
          userId: capture.userId,
          captureKey: capture.captureKey,
        );
        submittedCount++;
      } catch (error) {
        final message = error.toString();
        await store.recordFailure(
          userId: capture.userId,
          captureKey: capture.captureKey,
          message: message,
        );
        failures.add(message);
      }
    }
    final remaining = await store.pendingForUser(userId);
    return IdentityCaptureSyncResult(
      submittedCount: submittedCount,
      pendingCount: remaining.length,
      failures: List.unmodifiable(failures),
    );
  }
}
