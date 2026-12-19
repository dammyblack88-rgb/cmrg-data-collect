import 'interview_draft_store.dart';

class QueuedSubmission {
  const QueuedSubmission({
    required this.userId,
    required this.assignmentId,
    required this.formId,
    required this.versionId,
    required this.instanceId,
    required this.answers,
    required this.durationSeconds,
    required this.createdAt,
    required this.attemptCount,
    required this.needsAttention,
    this.startedAt,
    this.finishedAt,
    this.deviceSubmittedAt,
    this.elapsedDurationSeconds,
    this.activeDurationSeconds,
    this.timingEvents = const [],
    this.latitude,
    this.longitude,
    this.gpsAccuracy,
    this.gpsCapturedAt,
    this.lastError,
  });

  final int userId;
  final int assignmentId;
  final int formId;
  final int versionId;
  final String instanceId;
  final Map<String, Object?> answers;
  final int durationSeconds;
  final DateTime? startedAt;
  final DateTime? finishedAt;
  final DateTime? deviceSubmittedAt;
  final int? elapsedDurationSeconds;
  final int? activeDurationSeconds;
  final List<InterviewTimingEvent> timingEvents;
  final double? latitude;
  final double? longitude;
  final double? gpsAccuracy;
  final DateTime? gpsCapturedAt;
  final DateTime createdAt;
  final int attemptCount;
  final bool needsAttention;
  final String? lastError;
}

abstract interface class SubmissionOutboxStore {
  Future<QueuedSubmission> enqueue({
    required int userId,
    required int assignmentId,
    required int formId,
    required int versionId,
    required String instanceId,
    required Map<String, Object?> answers,
    required int durationSeconds,
    DateTime? startedAt,
    DateTime? finishedAt,
    DateTime? deviceSubmittedAt,
    int? elapsedDurationSeconds,
    int? activeDurationSeconds,
    List<InterviewTimingEvent> timingEvents = const [],
    double? latitude,
    double? longitude,
    double? gpsAccuracy,
    DateTime? gpsCapturedAt,
  });

  Future<List<QueuedSubmission>> pendingForUser(int userId);
  Future<List<QueuedSubmission>> needsAttentionForUser(int userId);
  Future<int> needsAttentionCount(int userId);
  Future<void> retryNeedsAttention(QueuedSubmission submission);
  Future<void> recordAttempt(QueuedSubmission submission);
  Future<void> recordFailure(
    QueuedSubmission submission, {
    required String message,
    required bool needsAttention,
  });
  Future<void> complete(QueuedSubmission submission);
}
