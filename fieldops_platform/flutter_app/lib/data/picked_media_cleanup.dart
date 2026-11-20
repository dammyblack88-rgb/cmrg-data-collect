import 'picked_media_cleanup_stub.dart'
    if (dart.library.io) 'picked_media_cleanup_io.dart'
    as implementation;

Future<void> cleanupPickedMedia(String path) =>
    implementation.cleanupPickedMedia(path);
