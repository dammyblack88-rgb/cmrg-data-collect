import 'dart:convert';
import 'dart:typed_data';

import 'package:cmrg_data_collect/data/cmrg_api.dart';
import 'package:cmrg_data_collect/data/identity_capture_outbox.dart';
import 'package:cmrg_data_collect/data/identity_capture_sync_service.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _TokenStore implements TokenStore {
  @override
  Future<String?> read() async => 'test-token';

  @override
  Future<void> write(String token) async {}

  @override
  Future<void> clear() async {}
}

QueuedIdentityCapture _capture() {
  final bytes = Uint8List.fromList([1, 2, 3, 4]);
  final capturedAt = DateTime.utc(2026, 11, 19, 9);
  return QueuedIdentityCapture(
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
}

Map<String, Object?> _verificationJson({DateTime? submittedAt}) => {
  'id': 42,
  'assignment_id': 13,
  'enumerator_id': 7,
  'media_asset_id': 11,
  'media_sha256': _capture().sha256,
  'challenge': 'turn_head',
  'latitude': 6.5,
  'longitude': 3.4,
  'accuracy': 9,
  'captured_at': '2026-11-19T09:00:00Z',
  'gps_captured_at': '2026-11-19T08:59:59Z',
  'created_at': '2026-11-19T09:00:00Z',
  'submitted_at': submittedAt?.toIso8601String(),
  'status': 'pending_review',
  'consent_given': true,
};

void main() {
  test(
    'failed create remains queued and retry reuses SHA-verified media upload',
    () async {
      final store = MemoryIdentityCaptureOutboxStore();
      final capture = _capture();
      await store.enqueue(capture);
      var mediaUploads = 0;
      var createAttempts = 0;
      var submits = 0;
      final api = CmrgApi(
        baseUri: Uri.parse('https://cmrg.example/api/'),
        tokenStore: _TokenStore(),
        client: MockClient((request) async {
          switch (request.url.path) {
            case '/api/media':
              mediaUploads++;
              return http.Response(
                jsonEncode({
                  'id': 11,
                  'name': capture.fileName,
                  'content_type': capture.contentType,
                  'size_bytes': capture.bytes.length,
                  'sha256': capture.sha256,
                }),
                200,
              );
            case '/api/identity-verifications':
              createAttempts++;
              if (createAttempts == 1) {
                return http.Response('{"detail":"retry later"}', 503);
              }
              return http.Response(jsonEncode(_verificationJson()), 200);
            case '/api/identity-verifications/42/submit':
              submits++;
              return http.Response(
                jsonEncode(
                  _verificationJson(
                    submittedAt: DateTime.utc(2026, 11, 19, 9, 1),
                  ),
                ),
                200,
              );
            default:
              fail('Unexpected API request: ${request.method} ${request.url}');
          }
        }),
      );
      final service = IdentityCaptureSyncService(store: store, api: api);

      final first = await service.synchronize(capture.userId);

      expect(first.submittedCount, 0);
      expect(first.pendingCount, 1);
      expect(first.failures, isNotEmpty);
      final retained = (await store.pendingForUser(capture.userId)).single;
      expect(retained.mediaAssetId, 11);
      expect(retained.verificationId, isNull);
      expect(retained.lastError, contains('retry later'));

      final second = await service.synchronize(capture.userId);

      expect(second.submittedCount, 1);
      expect(second.pendingCount, 0);
      expect(second.failures, isEmpty);
      expect(mediaUploads, 1);
      expect(createAttempts, 2);
      expect(submits, 1);
      expect(await store.pendingForUser(capture.userId), isEmpty);
    },
  );

  test('capture keys cannot be reused for a different queued image', () async {
    final store = MemoryIdentityCaptureOutboxStore();
    final capture = _capture();
    await store.enqueue(capture);
    final altered = Uint8List.fromList([4, 3, 2, 1]);
    final conflicting = QueuedIdentityCapture(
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
      bytes: altered,
      sha256: sha256.convert(altered).toString(),
      createdAt: capture.createdAt,
      attemptCount: 0,
    );

    await expectLater(store.enqueue(conflicting), throwsA(isA<StateError>()));
  });
}
