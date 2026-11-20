import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cmrg_data_collect/data/offline_field_export.dart';
import 'package:cmrg_data_collect/data/offline_media_outbox.dart';
import 'package:flutter_test/flutter_test.dart';

QueuedOfflineMedia media({
  String mediaKey = 'photo-1',
  String fileName = 'respondent.jpg',
  List<int> bytes = const [1, 2, 3],
  String instanceId = 'instance-123',
}) => QueuedOfflineMedia(
  userId: 42,
  instanceId: instanceId,
  mediaKey: mediaKey,
  questionName: 'evidence',
  fileName: fileName,
  contentType: 'image/jpeg',
  bytes: Uint8List.fromList(bytes),
  sha256: '039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a1a2011cfb81',
  createdAt: DateTime.utc(2026),
  attemptCount: 0,
);

void main() {
  test('selects only referenced attachments and de-duplicates references', () {
    final selected = resolveReferencedSubmissionMedia(
      answers: const {
        'front': {'offline_media_id': 'photo-1'},
        'back': {'offline_media_id': 'photo-1'},
      },
      availableMedia: [
        media(),
        media(mediaKey: 'unused-photo', fileName: 'unused.jpg'),
      ],
    );

    expect(selected, hasLength(1));
    expect(selected.single.mediaKey, 'photo-1');
  });

  test('refuses to create an export when a referenced file is missing', () {
    expect(
      () => resolveReferencedSubmissionMedia(
        answers: const {
          'audio': {'offline_media_id': 'missing-audio'},
        },
        availableMedia: const [],
      ),
      throwsStateError,
    );
  });

  test('ZIP contains the CSV and verified attachment bytes under media/', () {
    final bytes = buildOfflineFieldZip(
      csvFilename: 'field-export.csv',
      csvBytes: Uint8List.fromList(utf8.encode('record_type\r\nqueued')),
      media: [media()],
    );
    final archive = ZipDecoder().decodeBytes(bytes);

    expect(archive.files.map((file) => file.name).toSet(), {
      'field-export.csv',
      'media/instance-123/photo-1_respondent.jpg',
    });
    expect(
      archive.findFile('field-export.csv')!.readBytes(),
      utf8.encode('record_type\r\nqueued'),
    );
    expect(
      archive
          .findFile('media/instance-123/photo-1_respondent.jpg')!
          .readBytes(),
      [1, 2, 3],
    );
  });

  test('ZIP paths are safe and corrupted attachments are rejected', () {
    final safeZip = buildOfflineFieldZip(
      csvFilename: 'field-export.csv',
      csvBytes: Uint8List.fromList([1]),
      media: [media(instanceId: '../outside', fileName: '..\\outside.jpg')],
    );
    final names = ZipDecoder().decodeBytes(safeZip).files.map((f) => f.name);
    expect(names, contains('media/.._outside/photo-1_.._outside.jpg'));
    expect(names.any((name) => name.contains('../')), isFalse);

    expect(
      () => buildOfflineFieldZip(
        csvFilename: 'field-export.csv',
        csvBytes: Uint8List.fromList([1]),
        media: [
          media(bytes: const [1, 2, 4]),
        ],
      ),
      throwsFormatException,
    );
  });
}
