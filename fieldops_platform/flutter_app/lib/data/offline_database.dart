import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

part 'offline_database.g.dart';

class CachedAssignmentLists extends Table {
  IntColumn get userId => integer()();
  TextColumn get payload => text()();

  @override
  Set<Column<Object>> get primaryKey => {userId};
}

class CachedProjectEnumeratorAssignments extends Table {
  IntColumn get userId => integer()();
  IntColumn get assignmentId => integer()();
  IntColumn get projectId => integer()();
  IntColumn get formId => integer()();
  IntColumn get enumeratorId => integer()();
  TextColumn get payload => text()();

  @override
  Set<Column<Object>> get primaryKey => {userId, assignmentId};
}

class CachedUserSessions extends Table {
  IntColumn get userId => integer()();
  TextColumn get payload => text()();

  @override
  Set<Column<Object>> get primaryKey => {userId};
}

class CachedQuestionnaires extends Table {
  IntColumn get userId => integer()();
  IntColumn get assignmentId => integer()();
  IntColumn get formId => integer()();
  IntColumn get versionId => integer()();
  TextColumn get payload => text()();

  @override
  Set<Column<Object>> get primaryKey => {
    userId,
    assignmentId,
    formId,
    versionId,
  };
}

class CachedInterviewDrafts extends Table {
  IntColumn get userId => integer()();
  IntColumn get assignmentId => integer()();
  IntColumn get formId => integer()();
  IntColumn get versionId => integer()();
  TextColumn get payload => text()();

  @override
  Set<Column<Object>> get primaryKey => {
    userId,
    assignmentId,
    formId,
    versionId,
  };
}

class CachedSubmissionOutbox extends Table {
  IntColumn get userId => integer()();
  TextColumn get instanceId => text()();
  IntColumn get assignmentId => integer()();
  IntColumn get formId => integer()();
  IntColumn get versionId => integer()();
  TextColumn get payload => text()();
  TextColumn get status => text()();
  IntColumn get attemptCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  TextColumn get createdAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {userId, instanceId};
}

class CachedSubmittedInterviews extends Table {
  IntColumn get userId => integer()();
  TextColumn get instanceId => text()();
  IntColumn get serverSubmissionId => integer()();
  IntColumn get assignmentId => integer()();
  IntColumn get formId => integer()();
  IntColumn get versionId => integer()();
  TextColumn get answers => text()();
  TextColumn get acknowledgedAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {userId, instanceId};
}

class CachedSubmittedInterviewMedia extends Table {
  IntColumn get userId => integer()();
  TextColumn get instanceId => text()();
  TextColumn get mediaKey => text()();
  TextColumn get questionName => text()();
  TextColumn get fileName => text()();
  TextColumn get contentType => text()();
  BlobColumn get bytes => blob()();
  TextColumn get sha256 => text()();
  TextColumn get createdAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {userId, instanceId, mediaKey};
}

class CachedOfflineMedia extends Table {
  IntColumn get userId => integer()();
  TextColumn get instanceId => text()();
  TextColumn get mediaKey => text()();
  TextColumn get questionName => text()();
  TextColumn get fileName => text()();
  TextColumn get contentType => text()();
  BlobColumn get bytes => blob()();
  TextColumn get sha256 => text()();
  IntColumn get serverMediaId => integer().nullable()();
  IntColumn get attemptCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  TextColumn get createdAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {userId, mediaKey};
}

class CachedAudioRecordingChunks extends Table {
  IntColumn get userId => integer()();
  TextColumn get instanceId => text()();
  TextColumn get questionName => text()();
  IntColumn get chunkIndex => integer()();
  BlobColumn get bytes => blob()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {
    userId,
    instanceId,
    questionName,
    chunkIndex,
  };
}

class CachedLocationHistory extends Table {
  IntColumn get userId => integer()();
  TextColumn get clientId => text()();
  RealColumn get latitude => real()();
  RealColumn get longitude => real()();
  RealColumn get accuracy => real().nullable()();
  IntColumn get battery => integer().nullable()();
  TextColumn get capturedAt => text()();
  IntColumn get assignmentId => integer().nullable()();
  IntColumn get attemptCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  TextColumn get queuedAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {userId, clientId};
}

class CachedIdentityCaptures extends Table {
  IntColumn get userId => integer()();
  TextColumn get captureKey => text()();
  IntColumn get assignmentId => integer()();
  RealColumn get latitude => real()();
  RealColumn get longitude => real()();
  RealColumn get accuracy => real()();
  TextColumn get capturedAt => text()();
  TextColumn get gpsCapturedAt => text()();
  TextColumn get challenge => text()();
  TextColumn get consentedAt => text()();
  TextColumn get fileName => text()();
  TextColumn get contentType => text()();
  BlobColumn get bytes => blob()();
  TextColumn get sha256 => text()();
  IntColumn get mediaAssetId => integer().nullable()();
  IntColumn get verificationId => integer().nullable()();
  IntColumn get attemptCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  TextColumn get createdAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {userId, captureKey};
}

class CachedMessengerThreads extends Table {
  IntColumn get userId => integer()();
  IntColumn get threadId => integer()();
  TextColumn get payload => text()();

  @override
  Set<Column<Object>> get primaryKey => {userId, threadId};
}

class CachedMessengerMessages extends Table {
  IntColumn get userId => integer()();
  IntColumn get threadId => integer()();
  TextColumn get clientId => text()();
  TextColumn get payload => text()();
  BlobColumn get photoBytes => blob().nullable()();
  TextColumn get photoMime => text().nullable()();
  BoolColumn get pending => boolean().withDefault(const Constant(false))();
  TextColumn get createdAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {userId, clientId};
}

@DriftDatabase(
  tables: [
    CachedAssignmentLists,
    CachedProjectEnumeratorAssignments,
    CachedUserSessions,
    CachedQuestionnaires,
    CachedInterviewDrafts,
    CachedSubmissionOutbox,
    CachedSubmittedInterviews,
    CachedSubmittedInterviewMedia,
    CachedOfflineMedia,
    CachedAudioRecordingChunks,
    CachedLocationHistory,
    CachedIdentityCaptures,
    CachedMessengerThreads,
    CachedMessengerMessages,
  ],
)
class OfflineDatabase extends _$OfflineDatabase {
  OfflineDatabase(super.executor) {
    // Each account has a distinct encrypted file and key.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  }

  @override
  int get schemaVersion => 12;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) => migrator.createAll(),
    onUpgrade: (migrator, from, to) async {
      if (from < 2) await migrator.createTable(cachedInterviewDrafts);
      if (from < 3) await migrator.createTable(cachedSubmissionOutbox);
      if (from < 4) await migrator.createTable(cachedOfflineMedia);
      if (from < 5) await migrator.createTable(cachedAudioRecordingChunks);
      if (from < 6) await migrator.createTable(cachedLocationHistory);
      if (from < 7) await migrator.createTable(cachedIdentityCaptures);
      if (from < 8) {
        await migrator.createTable(cachedMessengerThreads);
        await migrator.createTable(cachedMessengerMessages);
      }
      if (from < 9) {
        await migrator.createTable(cachedProjectEnumeratorAssignments);
      }
      if (from < 10) await migrator.createTable(cachedUserSessions);
      if (from < 11) await migrator.createTable(cachedSubmittedInterviews);
      if (from < 12) await migrator.createTable(cachedSubmittedInterviewMedia);
    },
  );

  static final _keyPattern = RegExp(r'^[0-9a-fA-F]{64}$');

  static Future<OfflineDatabase> open({
    required String path,
    required String keyHex,
  }) async {
    if (!_keyPattern.hasMatch(keyHex)) {
      throw ArgumentError.value(
        keyHex,
        'keyHex',
        'Expected a 256-bit key encoded as 64 hexadecimal characters.',
      );
    }

    final file = File(path);
    await file.parent.create(recursive: true);
    final database = OfflineDatabase(
      NativeDatabase.createInBackground(
        file,
        setup: (rawDatabase) {
          if (rawDatabase.select('PRAGMA cipher;').isEmpty) {
            throw UnsupportedError(
              'SQLite3MultipleCiphers is not available in this build.',
            );
          }
          rawDatabase.execute('PRAGMA key = "x\'$keyHex\'";');
        },
      ),
    );
    var opened = false;
    try {
      await database
          .customSelect('SELECT count(*) FROM sqlite_master;')
          .getSingle();
      opened = true;
      return database;
    } finally {
      if (!opened) await database.close();
    }
  }
}
