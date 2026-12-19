import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

import 'offline_media_outbox.dart';

List<QueuedOfflineMedia> resolveReferencedSubmissionMedia({
  required Map<String, Object?> answers,
  required List<QueuedOfflineMedia> availableMedia,
}) {
  final referencedKeys = <String>{};
  _collectOfflineMediaKeys(answers, referencedKeys);
  final mediaByKey = {
    for (final media in availableMedia) media.mediaKey: media,
  };
  if (referencedKeys.any((key) => !mediaByKey.containsKey(key))) {
    throw StateError(
      'A referenced attachment is missing from the encrypted local media store. The ZIP was not created.',
    );
  }
  return [for (final key in referencedKeys) mediaByKey[key]!];
}

Uint8List buildOfflineFieldZip({
  required String csvFilename,
  required Uint8List csvBytes,
  required List<QueuedOfflineMedia> media,
}) {
  final safeCsvFilename = _safeZipPathComponent(csvFilename);
  final archive = Archive()
    ..addFile(ArchiveFile(safeCsvFilename, csvBytes.length, csvBytes));
  final archivePaths = {safeCsvFilename};
  for (final item in media) {
    if (item.bytes.isEmpty ||
        sha256.convert(item.bytes).toString() != item.sha256) {
      throw const FormatException(
        'An attachment failed its local integrity check; the ZIP was not created.',
      );
    }
    final path =
        'media/${_safeZipPathComponent(item.instanceId)}/'
        '${_safeZipPathComponent(item.mediaKey)}_'
        '${_safeZipPathComponent(item.fileName)}';
    if (!archivePaths.add(path)) {
      throw StateError('The ZIP contains a duplicate attachment path.');
    }
    archive.addFile(ArchiveFile(path, item.bytes.length, item.bytes));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void _collectOfflineMediaKeys(Object? value, Set<String> keys) {
  if (value is Map) {
    final key = value['offline_media_id'];
    if (key != null) {
      if (key is! String ||
          !RegExp(r'^[A-Za-z0-9._:-]{1,100}$').hasMatch(key)) {
        throw const FormatException(
          'The queued submission contains an invalid attachment reference.',
        );
      }
      keys.add(key);
      return;
    }
    for (final nested in value.values) {
      _collectOfflineMediaKeys(nested, keys);
    }
  } else if (value is List) {
    for (final nested in value) {
      _collectOfflineMediaKeys(nested, keys);
    }
  }
}

String _safeZipPathComponent(String value) {
  final safe = value.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  if (safe.isEmpty || safe == '.' || safe == '..') {
    throw const FormatException('An attachment has an invalid ZIP filename.');
  }
  return safe;
}
