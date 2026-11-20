import 'submission_outbox.dart';
import 'offline_media_outbox.dart';

class ArchivedSubmission {
  const ArchivedSubmission({
    required this.userId,
    required this.serverSubmissionId,
    required this.assignmentId,
    required this.formId,
    required this.versionId,
    required this.instanceId,
    required this.answers,
    required this.acknowledgedAt,
  });

  final int userId;
  final int serverSubmissionId;
  final int assignmentId;
  final int formId;
  final int versionId;
  final String instanceId;
  final Map<String, Object?> answers;
  final DateTime acknowledgedAt;
}

abstract interface class SubmittedInterviewArchiveStore {
  Future<void> recordAccepted(
    QueuedSubmission submission, {
    required int serverSubmissionId,
    required Map<String, Object?> answers,
    required List<QueuedOfflineMedia> media,
  });

  Future<List<ArchivedSubmission>> forUser(int userId);

  Future<List<QueuedOfflineMedia>> mediaForSubmission({
    required int userId,
    required String instanceId,
  });
}
