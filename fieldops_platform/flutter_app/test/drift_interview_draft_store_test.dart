import 'dart:io';

import 'package:cmrg_data_collect/data/drift_interview_draft_store.dart';
import 'package:cmrg_data_collect/data/interview_draft_store.dart';
import 'package:cmrg_data_collect/data/offline_database.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryInterviewDraftStore implements InterviewDraftStore {
  final Map<String, InterviewDraft> drafts = {};

  @override
  Future<InterviewDraft?> read(InterviewDraftKey key) async =>
      drafts[key.storageKey];

  @override
  Future<void> write(InterviewDraftKey key, InterviewDraft draft) async {
    drafts[key.storageKey] = draft;
  }

  @override
  Future<void> delete(InterviewDraftKey key) async {
    drafts.remove(key.storageKey);
  }
}

void main() {
  late Directory directory;
  late DriftInterviewDraftStore store;

  final key = InterviewDraftKey(
    userId: 42,
    assignmentId: 7,
    formId: 5,
    versionId: 12,
  );
  final draft = InterviewDraft(
    formId: 5,
    versionId: 12,
    assignmentId: 7,
    instanceId: 'stable-instance-id',
    startedAt: DateTime.utc(2026, 11, 18, 12),
    answers: const {'respondent_name': 'Ada Example'},
    activeDurationSeconds: 89,
    isPaused: true,
    timingEvents: [
      InterviewTimingEvent(
        eventId: 'a1b2c3d4e5f6g7h8',
        eventType: 'interview_paused',
        occurredAt: DateTime.utc(2026, 11, 18, 12, 1, 29),
      ),
    ],
  );

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('cmrg-drift-drafts-');
    store = DriftInterviewDraftStore(
      (userId) => OfflineDatabase.open(
        path: '${directory.path}${Platform.pathSeparator}draft-$userId.db',
        keyHex: userId.toRadixString(16).padLeft(64, '0'),
      ),
    );
  });

  test('stores drafts by account and pinned assignment version', () async {
    await store.write(key, draft);

    final restored = await store.read(key);
    expect(restored?.instanceId, draft.instanceId);
    expect(restored?.startedAt, draft.startedAt);
    expect(restored?.answers, draft.answers);
    expect(restored?.activeDurationSeconds, draft.activeDurationSeconds);
    expect(restored?.isPaused, isTrue);
    expect(
      restored?.timingEvents.single.eventId,
      draft.timingEvents.single.eventId,
    );
    expect(
      await store.read(
        InterviewDraftKey(
          userId: 19,
          assignmentId: 7,
          formId: 5,
          versionId: 12,
        ),
      ),
      isNull,
    );
    expect(
      await store.read(
        InterviewDraftKey(
          userId: 42,
          assignmentId: 7,
          formId: 5,
          versionId: 13,
        ),
      ),
      isNull,
    );

    await store.delete(key);
    expect(await store.read(key), isNull);
  });

  test('migrates a legacy draft only after encrypted persistence', () async {
    final legacy = MemoryInterviewDraftStore()..drafts[key.storageKey] = draft;
    final migrating = MigratingInterviewDraftStore(
      current: store,
      legacy: legacy,
    );

    expect((await migrating.read(key))?.answers, draft.answers);
    expect(legacy.drafts, isEmpty);
    expect((await store.read(key))?.instanceId, draft.instanceId);
  });

  test('rejects a draft that does not match its assignment key', () async {
    final mismatched = InterviewDraft(
      formId: 5,
      versionId: 13,
      assignmentId: 7,
      instanceId: 'wrong-version',
      startedAt: draft.startedAt,
      answers: const {},
    );

    await expectLater(store.write(key, mismatched), throwsArgumentError);
  });

  tearDown(() async {
    await store.close();
    await directory.delete(recursive: true);
  });
}
