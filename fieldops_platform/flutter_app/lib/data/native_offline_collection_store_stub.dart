import 'interview_draft_store.dart';
import 'identity_capture_outbox.dart';
import 'offline_media_outbox.dart';
import 'offline_collection_store.dart';
import 'location_tracking.dart';
import 'submission_outbox.dart';

class NativeOfflineStores {
  const NativeOfflineStores({
    required this.collectionStore,
    required this.draftStore,
    required this.submissionOutbox,
    required this.mediaOutbox,
    required this.identityCaptureOutbox,
    this.locationHistoryStore,
  });

  final OfflineCollectionStore collectionStore;
  final InterviewDraftStore draftStore;
  final SubmissionOutboxStore submissionOutbox;
  final OfflineMediaOutboxStore mediaOutbox;
  final IdentityCaptureOutboxStore identityCaptureOutbox;
  final LocationHistoryStore? locationHistoryStore;
}

NativeOfflineStores? createOfflineStores() => null;
