import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class InterviewTimingEvent {
  const InterviewTimingEvent({
    required this.eventId,
    required this.eventType,
    required this.occurredAt,
    this.context,
  });

  static const eventTypes = {
    'questionnaire_opened',
    'interview_started',
    'interview_paused',
    'interview_resumed',
    'app_backgrounded',
    'app_resumed',
    'draft_recovered',
    'answer_activity',
    'interview_completed',
    'submission_queued',
  };

  final String eventId;
  final String eventType;
  final DateTime occurredAt;
  final String? context;

  Map<String, Object?> toJson() => {
    'event_id': eventId,
    'event_type': eventType,
    'occurred_at': occurredAt.toUtc().toIso8601String(),
    if (context != null) 'context': context,
  };

  factory InterviewTimingEvent.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException(
        'The saved interview timing event is invalid.',
      );
    }
    final eventId = value['event_id'];
    final eventType = value['event_type'];
    final occurredAtText = value['occurred_at'];
    final context = value['context'];
    final occurredAt = DateTime.tryParse(occurredAtText as String? ?? '');
    if (eventId is! String ||
        !RegExp(r'^[A-Za-z0-9._:-]{8,100}$').hasMatch(eventId) ||
        eventType is! String ||
        !eventTypes.contains(eventType) ||
        occurredAt == null ||
        occurredAt.isUtc == false ||
        (context != null && (context is! String || context.length > 160))) {
      throw const FormatException(
        'The saved interview timing event is invalid.',
      );
    }
    return InterviewTimingEvent(
      eventId: eventId,
      eventType: eventType,
      occurredAt: occurredAt,
      context: context as String?,
    );
  }
}

class InterviewDraftKey {
  const InterviewDraftKey({
    required this.userId,
    required this.assignmentId,
    required this.formId,
    required this.versionId,
  });

  final int userId;
  final int assignmentId;
  final int formId;
  final int versionId;

  String get storageKey =>
      'cmrg_draft_v1_u${userId}_a${assignmentId}_f${formId}_v$versionId';
}

class InterviewDraft {
  const InterviewDraft({
    required this.formId,
    required this.versionId,
    required this.assignmentId,
    required this.instanceId,
    required this.startedAt,
    required this.answers,
    this.activeDurationSeconds = 0,
    this.isPaused = false,
    this.timingEvents = const [],
  });

  final int formId;
  final int versionId;
  final int assignmentId;
  final String instanceId;
  final DateTime startedAt;
  final Map<String, Object?> answers;
  final int activeDurationSeconds;
  final bool isPaused;
  final List<InterviewTimingEvent> timingEvents;

  Map<String, Object?> toJson() => {
    'form_id': formId,
    'version_id': versionId,
    'assignment_id': assignmentId,
    'instance_id': instanceId,
    'started_at': startedAt.toUtc().toIso8601String(),
    'active_duration_seconds': activeDurationSeconds,
    'is_paused': isPaused,
    'timing_events': timingEvents.map((event) => event.toJson()).toList(),
    'answers': answers,
  };

  factory InterviewDraft.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('The saved interview draft is invalid.');
    }
    final answers = value['answers'];
    final startedAt = DateTime.tryParse(value['started_at'] as String? ?? '');
    final activeDurationSeconds = value['active_duration_seconds'] ?? 0;
    final isPaused = value['is_paused'] ?? false;
    final rawTimingEvents = value['timing_events'] ?? const [];
    if (value['form_id'] is! int ||
        value['version_id'] is! int ||
        value['assignment_id'] is! int ||
        value['instance_id'] is! String ||
        startedAt == null ||
        answers is! Map<String, dynamic> ||
        activeDurationSeconds is! int ||
        activeDurationSeconds < 0 ||
        isPaused is! bool ||
        rawTimingEvents is! List) {
      throw const FormatException('The saved interview draft is incomplete.');
    }
    final timingEvents = rawTimingEvents
        .map(InterviewTimingEvent.fromJson)
        .toList(growable: false);
    return InterviewDraft(
      formId: value['form_id'] as int,
      versionId: value['version_id'] as int,
      assignmentId: value['assignment_id'] as int,
      instanceId: value['instance_id'] as String,
      startedAt: startedAt,
      answers: Map<String, Object?>.from(answers),
      activeDurationSeconds: activeDurationSeconds,
      isPaused: isPaused,
      timingEvents: timingEvents,
    );
  }
}

abstract interface class InterviewDraftStore {
  Future<InterviewDraft?> read(InterviewDraftKey key);
  Future<void> write(InterviewDraftKey key, InterviewDraft draft);
  Future<void> delete(InterviewDraftKey key);
}

class SecureInterviewDraftStore implements InterviewDraftStore {
  SecureInterviewDraftStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<InterviewDraft?> read(InterviewDraftKey key) async {
    final value = await _storage.read(key: key.storageKey);
    if (value == null) return null;
    final draft = InterviewDraft.fromJson(jsonDecode(value));
    if (draft.formId != key.formId ||
        draft.versionId != key.versionId ||
        draft.assignmentId != key.assignmentId) {
      throw const FormatException(
        'The saved interview draft does not match this assignment.',
      );
    }
    return draft;
  }

  @override
  Future<void> write(InterviewDraftKey key, InterviewDraft draft) async {
    if (draft.formId != key.formId ||
        draft.versionId != key.versionId ||
        draft.assignmentId != key.assignmentId) {
      throw ArgumentError(
        'Interview draft identifiers do not match the storage key.',
      );
    }
    await _storage.write(
      key: key.storageKey,
      value: jsonEncode(draft.toJson()),
    );
  }

  @override
  Future<void> delete(InterviewDraftKey key) =>
      _storage.delete(key: key.storageKey);
}
