import 'dart:io';

Future<void> cleanupPickedMedia(String path) async {
  if (path.isEmpty) return;
  final file = File(path);
  if (await file.exists()) await file.delete();
}
