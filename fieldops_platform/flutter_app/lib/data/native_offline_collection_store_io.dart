import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import 'cached_offline_database_provider.dart';
import 'drift_interview_draft_store.dart';
import 'drift_identity_capture_outbox_store.dart';
import 'drift_location_history_store.dart';
import 'drift_offline_media_outbox_store.dart';
import 'drift_offline_collection_store.dart';
import 'drift_field_messenger_store.dart';
import 'drift_offline_session_store.dart';
import 'drift_submission_outbox_store.dart';
import 'drift_submitted_interview_archive_store.dart';
import 'field_messenger_store.dart';
import 'interview_draft_store.dart';
import 'identity_capture_outbox.dart';
import 'location_tracking.dart';
import 'offline_collection_store.dart';
import 'offline_database.dart';
import 'offline_database_key_store.dart';
import 'offline_media_outbox.dart';
import 'offline_session_store.dart';
import 'submission_outbox.dart';
import 'submitted_interview_archive.dart';

class NativeOfflineStores {
  const NativeOfflineStores({
    required this.collectionStore,
    required this.draftStore,
    required this.submissionOutbox,
    required this.submittedInterviewArchive,
    required this.mediaOutbox,
    required this.identityCaptureOutbox,
    this.fieldMessengerStore,
    required this.ensureOfflineKey,
    required this.readOfflineKey,
    this.locationHistoryStore,
    required this.offlineSessionStore,
  });

  final OfflineCollectionStore collectionStore;
  final InterviewDraftStore draftStore;
  final SubmissionOutboxStore submissionOutbox;
  final SubmittedInterviewArchiveStore submittedInterviewArchive;
  final OfflineMediaOutboxStore mediaOutbox;
  final IdentityCaptureOutboxStore identityCaptureOutbox;
  final FieldMessengerStore? fieldMessengerStore;
  final Future<String> Function(int userId) ensureOfflineKey;
  final Future<String?> Function(int userId) readOfflineKey;
  final LocationHistoryStore? locationHistoryStore;
  final OfflineSessionStore offlineSessionStore;
}

NativeOfflineStores? createOfflineStores() {
  const secureStorage = FlutterSecureStorage();
  final keyStore = SecureOfflineDatabaseKeyStore(
    storage: FlutterSecureDatabaseKeyStorage(storage: secureStorage),
  );
  final databaseProvider = CachedOfflineDatabaseProvider((userId) async {
    final directory = await getApplicationSupportDirectory();
    final file = File(
      '${directory.path}${Platform.pathSeparator}cmrg_offline_v1_u$userId.db',
    );
    final key = await keyStore.getOrCreateKey(
      userId: userId,
      databaseExists: await file.exists(),
    );
    return OfflineDatabase.open(path: file.path, keyHex: key);
  });
  Future<File> databaseFileForUser(int userId) async {
    final directory = await getApplicationSupportDirectory();
    return File(
      '${directory.path}${Platform.pathSeparator}cmrg_offline_v1_u$userId.db',
    );
  }

  Future<String> ensureOfflineKey(int userId) async {
    final file = await databaseFileForUser(userId);
    return keyStore.getOrCreateKey(
      userId: userId,
      databaseExists: await file.exists(),
    );
  }

  Future<String?> readOfflineKey(int userId) =>
      keyStore.readExistingKey(userId: userId);

  final currentCollectionStore = DriftOfflineCollectionStore(
    databaseProvider.call,
  );
  final currentDraftStore = DriftInterviewDraftStore(databaseProvider.call);
  final submissionOutbox = DriftSubmissionOutboxStore(databaseProvider.call);
  final submittedInterviewArchive = DriftSubmittedInterviewArchiveStore(
    databaseProvider.call,
  );
  final mediaOutbox = DriftOfflineMediaOutboxStore(databaseProvider.call);
  final identityCaptureOutbox = DriftIdentityCaptureOutboxStore(
    databaseProvider.call,
  );
  final fieldMessengerStore = DriftFieldMessengerStore(databaseProvider.call);
  final locationHistoryStore = DriftLocationHistoryStore(databaseProvider.call);
  final offlineSessionStore = DriftOfflineSessionStore(
    databaseProvider.call,
    pointerStorage: SecureOfflineSessionPointerStorage(storage: secureStorage),
  );
  final legacy = SecureOfflineCollectionStore(
    storage: FlutterSecureCollectionStorage(storage: secureStorage),
  );
  final legacyDraftStore = SecureInterviewDraftStore(storage: secureStorage);
  return NativeOfflineStores(
    collectionStore: MigratingOfflineCollectionStore(
      current: currentCollectionStore,
      legacy: legacy,
    ),
    draftStore: MigratingInterviewDraftStore(
      current: currentDraftStore,
      legacy: legacyDraftStore,
    ),
    submissionOutbox: submissionOutbox,
    submittedInterviewArchive: submittedInterviewArchive,
    mediaOutbox: mediaOutbox,
    identityCaptureOutbox: identityCaptureOutbox,
    fieldMessengerStore: fieldMessengerStore,
    ensureOfflineKey: ensureOfflineKey,
    readOfflineKey: readOfflineKey,
    locationHistoryStore: locationHistoryStore,
    offlineSessionStore: offlineSessionStore,
  );
}
