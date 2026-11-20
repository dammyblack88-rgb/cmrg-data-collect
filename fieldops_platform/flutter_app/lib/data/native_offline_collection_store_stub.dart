import 'interview_draft_store.dart';
import 'identity_capture_outbox.dart';
import 'offline_media_outbox.dart';
import 'offline_collection_store.dart';
import 'location_tracking.dart';
import 'submission_outbox.dart';
import 'field_messenger_store.dart';

class NativeOfflineStores {
  const NativeOfflineStores({
    required this.collectionStore,
    required this.draftStore,
    required this.submissionOutbox,
    required this.mediaOutbox,
    required this.identityCaptureOutbox,
    this.ensureOfflineKey,
    this.readOfflineKey,
    this.locationHistoryStore,
    this.fieldMessengerStore,
  });

  final OfflineCollectionStore collectionStore;
  final InterviewDraftStore draftStore;
  final SubmissionOutboxStore submissionOutbox;
  final OfflineMediaOutboxStore mediaOutbox;
  final IdentityCaptureOutboxStore identityCaptureOutbox;
  final Future<String> Function(int userId)? ensureOfflineKey;
  final Future<String?> Function(int userId)? readOfflineKey;
  final LocationHistoryStore? locationHistoryStore;
  final FieldMessengerStore? fieldMessengerStore;
}

NativeOfflineStores? createOfflineStores() => null;
