import 'dart:typed_data';

import 'package:cmrg_data_collect/data/drift_identity_capture_outbox_store.dart';
import 'package:cmrg_data_collect/data/identity_capture_outbox.dart';
import 'package:cmrg_data_collect/data/offline_database.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late OfflineDatabase database;
  late DriftIdentityCaptureOutboxStore store;

  setUp(() {
    database = OfflineDatabase(NativeDatabase.memory());
    store = DriftIdentityCaptureOutboxStore((_) async => database);
  });

  tearDown(() async {
    await database.close();
  });

  test('persists identity capture metadata and image for safe retry', () async {
    final bytes = Uint8List.fromList([1, 2, 3, 4]);
    final capturedAt = DateTime.utc(2026, 11, 19, 9);
    final capture = QueuedIdentityCapture(
      userId: 7,
      captureKey: 'capture-key-0001',
      assignmentId: 13,
      latitude: 6.5,
      longitude: 3.4,
      accuracy: 9,
      capturedAt: capturedAt,
      gpsCapturedAt: capturedAt.subtract(const Duration(seconds: 1)),
      challenge: 'turn_head',
      consentedAt: capturedAt.subtract(const Duration(seconds: 3)),
      fileName: 'selfie-capture-key-0001.jpg',
      contentType: 'image/jpeg',
      bytes: bytes,
      sha256: sha256.convert(bytes).toString(),
      createdAt: capturedAt,
      attemptCount: 0,
    );

    await store.enqueue(capture);
    await store.enqueue(capture);
    await store.recordAttempt(
      userId: capture.userId,
      captureKey: capture.captureKey,
    );
    await store.markMediaUploaded(
      userId: capture.userId,
      captureKey: capture.captureKey,
      mediaAssetId: 11,
    );
    await store.markVerificationCreated(
      userId: capture.userId,
      captureKey: capture.captureKey,
      verificationId: 42,
    );
    await store.recordFailure(
      userId: capture.userId,
      captureKey: capture.captureKey,
      message: 'Connection interrupted',
    );

    final pending = await store.pendingForUser(capture.userId);
    expect(pending, hasLength(1));
    expect(pending.single.assignmentId, capture.assignmentId);
    expect(pending.single.bytes, bytes);
    expect(pending.single.sha256, capture.sha256);
    expect(pending.single.challenge, 'turn_head');
    expect(pending.single.consentedAt, capture.consentedAt);
    expect(pending.single.mediaAssetId, 11);
    expect(pending.single.verificationId, 42);
    expect(pending.single.attemptCount, 1);
    expect(pending.single.lastError, 'Connection interrupted');
  });

  test('rejects reusing a capture key for altered image data', () async {
    final bytes = Uint8List.fromList([1, 2, 3, 4]);
    final capturedAt = DateTime.utc(2026, 11, 19, 9);
    final capture = QueuedIdentityCapture(
      userId: 7,
      captureKey: 'capture-key-0002',
      assignmentId: 13,
      latitude: 6.5,
      longitude: 3.4,
      accuracy: 9,
      capturedAt: capturedAt,
      gpsCapturedAt: capturedAt,
      challenge: 'hold_still',
      consentedAt: capturedAt,
      fileName: 'selfie-capture-key-0002.jpg',
      contentType: 'image/jpeg',
      bytes: bytes,
      sha256: sha256.convert(bytes).toString(),
      createdAt: capturedAt,
      attemptCount: 0,
    );
    await store.enqueue(capture);
    final changedBytes = Uint8List.fromList([4, 3, 2, 1]);
    final changed = QueuedIdentityCapture(
      userId: capture.userId,
      captureKey: capture.captureKey,
      assignmentId: capture.assignmentId,
      latitude: capture.latitude,
      longitude: capture.longitude,
      accuracy: capture.accuracy,
      capturedAt: capture.capturedAt,
      gpsCapturedAt: capture.gpsCapturedAt,
      challenge: capture.challenge,
      consentedAt: capture.consentedAt,
      fileName: capture.fileName,
      contentType: capture.contentType,
      bytes: changedBytes,
      sha256: sha256.convert(changedBytes).toString(),
      createdAt: capture.createdAt,
      attemptCount: 0,
    );

    await expectLater(store.enqueue(changed), throwsA(isA<StateError>()));
  });
}
