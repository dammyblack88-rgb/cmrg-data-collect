import 'interview_draft_store.dart';
import 'identity_capture_outbox.dart';
import 'offline_media_outbox.dart';
import 'offline_collection_store.dart';
import 'location_tracking.dart';
import 'submission_outbox.dart';
import 'submitted_interview_archive.dart';
import 'field_messenger_store.dart';
import 'offline_session_store.dart';

class NativeOfflineStores {
  const NativeOfflineStores({
    required this.collectionStore,
    required this.draftStore,
    required this.submissionOutbox,
    this.submittedInterviewArchive,
    required this.mediaOutbox,
    required this.identityCaptureOutbox,
    this.ensureOfflineKey,
    this.readOfflineKey,
    this.locationHistoryStore,
    this.fieldMessengerStore,
    this.offlineSessionStore,
  });

  final OfflineCollectionStore collectionStore;
  final InterviewDraftStore draftStore;
  final SubmissionOutboxStore submissionOutbox;
  final SubmittedInterviewArchiveStore? submittedInterviewArchive;
  final OfflineMediaOutboxStore mediaOutbox;
  final IdentityCaptureOutboxStore identityCaptureOutbox;
  final Future<String> Function(int userId)? ensureOfflineKey;
  final Future<String?> Function(int userId)? readOfflineKey;
  final LocationHistoryStore? locationHistoryStore;
  final FieldMessengerStore? fieldMessengerStore;
  final OfflineSessionStore? offlineSessionStore;
}

NativeOfflineStores? createOfflineStores() => null;
