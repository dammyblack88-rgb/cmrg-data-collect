// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'offline_database.dart';

// ignore_for_file: type=lint
class $CachedAssignmentListsTable extends CachedAssignmentLists
    with TableInfo<$CachedAssignmentListsTable, CachedAssignmentList> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedAssignmentListsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<int> userId = GeneratedColumn<int>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [userId, payload];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_assignment_lists';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedAssignmentList> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId};
  @override
  CachedAssignmentList map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedAssignmentList(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_id'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
    );
  }

  @override
  $CachedAssignmentListsTable createAlias(String alias) {
    return $CachedAssignmentListsTable(attachedDatabase, alias);
  }
}

class CachedAssignmentList extends DataClass
    implements Insertable<CachedAssignmentList> {
  final int userId;
  final String payload;
  const CachedAssignmentList({required this.userId, required this.payload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<int>(userId);
    map['payload'] = Variable<String>(payload);
    return map;
  }

  CachedAssignmentListsCompanion toCompanion(bool nullToAbsent) {
    return CachedAssignmentListsCompanion(
      userId: Value(userId),
      payload: Value(payload),
    );
  }

  factory CachedAssignmentList.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedAssignmentList(
      userId: serializer.fromJson<int>(json['userId']),
      payload: serializer.fromJson<String>(json['payload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<int>(userId),
      'payload': serializer.toJson<String>(payload),
    };
  }

  CachedAssignmentList copyWith({int? userId, String? payload}) =>
      CachedAssignmentList(
        userId: userId ?? this.userId,
        payload: payload ?? this.payload,
      );
  CachedAssignmentList copyWithCompanion(CachedAssignmentListsCompanion data) {
    return CachedAssignmentList(
      userId: data.userId.present ? data.userId.value : this.userId,
      payload: data.payload.present ? data.payload.value : this.payload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedAssignmentList(')
          ..write('userId: $userId, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(userId, payload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedAssignmentList &&
          other.userId == this.userId &&
          other.payload == this.payload);
}

class CachedAssignmentListsCompanion
    extends UpdateCompanion<CachedAssignmentList> {
  final Value<int> userId;
  final Value<String> payload;
  const CachedAssignmentListsCompanion({
    this.userId = const Value.absent(),
    this.payload = const Value.absent(),
  });
  CachedAssignmentListsCompanion.insert({
    this.userId = const Value.absent(),
    required String payload,
  }) : payload = Value(payload);
  static Insertable<CachedAssignmentList> custom({
    Expression<int>? userId,
    Expression<String>? payload,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (payload != null) 'payload': payload,
    });
  }

  CachedAssignmentListsCompanion copyWith({
    Value<int>? userId,
    Value<String>? payload,
  }) {
    return CachedAssignmentListsCompanion(
      userId: userId ?? this.userId,
      payload: payload ?? this.payload,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<int>(userId.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedAssignmentListsCompanion(')
          ..write('userId: $userId, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }
}

class $CachedProjectEnumeratorAssignmentsTable
    extends CachedProjectEnumeratorAssignments
    with
        TableInfo<
          $CachedProjectEnumeratorAssignmentsTable,
          CachedProjectEnumeratorAssignment
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedProjectEnumeratorAssignmentsTable(
    this.attachedDatabase, [
    this._alias,
  ]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<int> userId = GeneratedColumn<int>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assignmentIdMeta = const VerificationMeta(
    'assignmentId',
  );
  @override
  late final GeneratedColumn<int> assignmentId = GeneratedColumn<int>(
    'assignment_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _projectIdMeta = const VerificationMeta(
    'projectId',
  );
  @override
  late final GeneratedColumn<int> projectId = GeneratedColumn<int>(
    'project_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _formIdMeta = const VerificationMeta('formId');
  @override
  late final GeneratedColumn<int> formId = GeneratedColumn<int>(
    'form_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _enumeratorIdMeta = const VerificationMeta(
    'enumeratorId',
  );
  @override
  late final GeneratedColumn<int> enumeratorId = GeneratedColumn<int>(
    'enumerator_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    assignmentId,
    projectId,
    formId,
    enumeratorId,
    payload,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_project_enumerator_assignments';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedProjectEnumeratorAssignment> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('assignment_id')) {
      context.handle(
        _assignmentIdMeta,
        assignmentId.isAcceptableOrUnknown(
          data['assignment_id']!,
          _assignmentIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_assignmentIdMeta);
    }
    if (data.containsKey('project_id')) {
      context.handle(
        _projectIdMeta,
        projectId.isAcceptableOrUnknown(data['project_id']!, _projectIdMeta),
      );
    } else if (isInserting) {
      context.missing(_projectIdMeta);
    }
    if (data.containsKey('form_id')) {
      context.handle(
        _formIdMeta,
        formId.isAcceptableOrUnknown(data['form_id']!, _formIdMeta),
      );
    } else if (isInserting) {
      context.missing(_formIdMeta);
    }
    if (data.containsKey('enumerator_id')) {
      context.handle(
        _enumeratorIdMeta,
        enumeratorId.isAcceptableOrUnknown(
          data['enumerator_id']!,
          _enumeratorIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_enumeratorIdMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, assignmentId};
  @override
  CachedProjectEnumeratorAssignment map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedProjectEnumeratorAssignment(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_id'],
      )!,
      assignmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}assignment_id'],
      )!,
      projectId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}project_id'],
      )!,
      formId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}form_id'],
      )!,
      enumeratorId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}enumerator_id'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
    );
  }

  @override
  $CachedProjectEnumeratorAssignmentsTable createAlias(String alias) {
    return $CachedProjectEnumeratorAssignmentsTable(attachedDatabase, alias);
  }
}

class CachedProjectEnumeratorAssignment extends DataClass
    implements Insertable<CachedProjectEnumeratorAssignment> {
  final int userId;
  final int assignmentId;
  final int projectId;
  final int formId;
  final int enumeratorId;
  final String payload;
  const CachedProjectEnumeratorAssignment({
    required this.userId,
    required this.assignmentId,
    required this.projectId,
    required this.formId,
    required this.enumeratorId,
    required this.payload,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<int>(userId);
    map['assignment_id'] = Variable<int>(assignmentId);
    map['project_id'] = Variable<int>(projectId);
    map['form_id'] = Variable<int>(formId);
    map['enumerator_id'] = Variable<int>(enumeratorId);
    map['payload'] = Variable<String>(payload);
    return map;
  }

  CachedProjectEnumeratorAssignmentsCompanion toCompanion(bool nullToAbsent) {
    return CachedProjectEnumeratorAssignmentsCompanion(
      userId: Value(userId),
      assignmentId: Value(assignmentId),
      projectId: Value(projectId),
      formId: Value(formId),
      enumeratorId: Value(enumeratorId),
      payload: Value(payload),
    );
  }

  factory CachedProjectEnumeratorAssignment.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedProjectEnumeratorAssignment(
      userId: serializer.fromJson<int>(json['userId']),
      assignmentId: serializer.fromJson<int>(json['assignmentId']),
      projectId: serializer.fromJson<int>(json['projectId']),
      formId: serializer.fromJson<int>(json['formId']),
      enumeratorId: serializer.fromJson<int>(json['enumeratorId']),
      payload: serializer.fromJson<String>(json['payload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<int>(userId),
      'assignmentId': serializer.toJson<int>(assignmentId),
      'projectId': serializer.toJson<int>(projectId),
      'formId': serializer.toJson<int>(formId),
      'enumeratorId': serializer.toJson<int>(enumeratorId),
      'payload': serializer.toJson<String>(payload),
    };
  }

  CachedProjectEnumeratorAssignment copyWith({
    int? userId,
    int? assignmentId,
    int? projectId,
    int? formId,
    int? enumeratorId,
    String? payload,
  }) => CachedProjectEnumeratorAssignment(
    userId: userId ?? this.userId,
    assignmentId: assignmentId ?? this.assignmentId,
    projectId: projectId ?? this.projectId,
    formId: formId ?? this.formId,
    enumeratorId: enumeratorId ?? this.enumeratorId,
    payload: payload ?? this.payload,
  );
  CachedProjectEnumeratorAssignment copyWithCompanion(
    CachedProjectEnumeratorAssignmentsCompanion data,
  ) {
    return CachedProjectEnumeratorAssignment(
      userId: data.userId.present ? data.userId.value : this.userId,
      assignmentId: data.assignmentId.present
          ? data.assignmentId.value
          : this.assignmentId,
      projectId: data.projectId.present ? data.projectId.value : this.projectId,
      formId: data.formId.present ? data.formId.value : this.formId,
      enumeratorId: data.enumeratorId.present
          ? data.enumeratorId.value
          : this.enumeratorId,
      payload: data.payload.present ? data.payload.value : this.payload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedProjectEnumeratorAssignment(')
          ..write('userId: $userId, ')
          ..write('assignmentId: $assignmentId, ')
          ..write('projectId: $projectId, ')
          ..write('formId: $formId, ')
          ..write('enumeratorId: $enumeratorId, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    assignmentId,
    projectId,
    formId,
    enumeratorId,
    payload,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedProjectEnumeratorAssignment &&
          other.userId == this.userId &&
          other.assignmentId == this.assignmentId &&
          other.projectId == this.projectId &&
          other.formId == this.formId &&
          other.enumeratorId == this.enumeratorId &&
          other.payload == this.payload);
}

class CachedProjectEnumeratorAssignmentsCompanion
    extends UpdateCompanion<CachedProjectEnumeratorAssignment> {
  final Value<int> userId;
  final Value<int> assignmentId;
  final Value<int> projectId;
  final Value<int> formId;
  final Value<int> enumeratorId;
  final Value<String> payload;
  final Value<int> rowid;
  const CachedProjectEnumeratorAssignmentsCompanion({
    this.userId = const Value.absent(),
    this.assignmentId = const Value.absent(),
    this.projectId = const Value.absent(),
    this.formId = const Value.absent(),
    this.enumeratorId = const Value.absent(),
    this.payload = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedProjectEnumeratorAssignmentsCompanion.insert({
    required int userId,
    required int assignmentId,
    required int projectId,
    required int formId,
    required int enumeratorId,
    required String payload,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       assignmentId = Value(assignmentId),
       projectId = Value(projectId),
       formId = Value(formId),
       enumeratorId = Value(enumeratorId),
       payload = Value(payload);
  static Insertable<CachedProjectEnumeratorAssignment> custom({
    Expression<int>? userId,
    Expression<int>? assignmentId,
    Expression<int>? projectId,
    Expression<int>? formId,
    Expression<int>? enumeratorId,
    Expression<String>? payload,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (assignmentId != null) 'assignment_id': assignmentId,
      if (projectId != null) 'project_id': projectId,
      if (formId != null) 'form_id': formId,
      if (enumeratorId != null) 'enumerator_id': enumeratorId,
      if (payload != null) 'payload': payload,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedProjectEnumeratorAssignmentsCompanion copyWith({
    Value<int>? userId,
    Value<int>? assignmentId,
    Value<int>? projectId,
    Value<int>? formId,
    Value<int>? enumeratorId,
    Value<String>? payload,
    Value<int>? rowid,
  }) {
    return CachedProjectEnumeratorAssignmentsCompanion(
      userId: userId ?? this.userId,
      assignmentId: assignmentId ?? this.assignmentId,
      projectId: projectId ?? this.projectId,
      formId: formId ?? this.formId,
      enumeratorId: enumeratorId ?? this.enumeratorId,
      payload: payload ?? this.payload,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<int>(userId.value);
    }
    if (assignmentId.present) {
      map['assignment_id'] = Variable<int>(assignmentId.value);
    }
    if (projectId.present) {
      map['project_id'] = Variable<int>(projectId.value);
    }
    if (formId.present) {
      map['form_id'] = Variable<int>(formId.value);
    }
    if (enumeratorId.present) {
      map['enumerator_id'] = Variable<int>(enumeratorId.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedProjectEnumeratorAssignmentsCompanion(')
          ..write('userId: $userId, ')
          ..write('assignmentId: $assignmentId, ')
          ..write('projectId: $projectId, ')
          ..write('formId: $formId, ')
          ..write('enumeratorId: $enumeratorId, ')
          ..write('payload: $payload, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedUserSessionsTable extends CachedUserSessions
    with TableInfo<$CachedUserSessionsTable, CachedUserSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedUserSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<int> userId = GeneratedColumn<int>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [userId, payload];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_user_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedUserSession> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId};
  @override
  CachedUserSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedUserSession(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_id'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
    );
  }

  @override
  $CachedUserSessionsTable createAlias(String alias) {
    return $CachedUserSessionsTable(attachedDatabase, alias);
  }
}

class CachedUserSession extends DataClass
    implements Insertable<CachedUserSession> {
  final int userId;
  final String payload;
  const CachedUserSession({required this.userId, required this.payload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<int>(userId);
    map['payload'] = Variable<String>(payload);
    return map;
  }

  CachedUserSessionsCompanion toCompanion(bool nullToAbsent) {
    return CachedUserSessionsCompanion(
      userId: Value(userId),
      payload: Value(payload),
    );
  }

  factory CachedUserSession.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedUserSession(
      userId: serializer.fromJson<int>(json['userId']),
      payload: serializer.fromJson<String>(json['payload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<int>(userId),
      'payload': serializer.toJson<String>(payload),
    };
  }

  CachedUserSession copyWith({int? userId, String? payload}) =>
      CachedUserSession(
        userId: userId ?? this.userId,
        payload: payload ?? this.payload,
      );
  CachedUserSession copyWithCompanion(CachedUserSessionsCompanion data) {
    return CachedUserSession(
      userId: data.userId.present ? data.userId.value : this.userId,
      payload: data.payload.present ? data.payload.value : this.payload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedUserSession(')
          ..write('userId: $userId, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(userId, payload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedUserSession &&
          other.userId == this.userId &&
          other.payload == this.payload);
}

class CachedUserSessionsCompanion extends UpdateCompanion<CachedUserSession> {
  final Value<int> userId;
  final Value<String> payload;
  const CachedUserSessionsCompanion({
    this.userId = const Value.absent(),
    this.payload = const Value.absent(),
  });
  CachedUserSessionsCompanion.insert({
    this.userId = const Value.absent(),
    required String payload,
  }) : payload = Value(payload);
  static Insertable<CachedUserSession> custom({
    Expression<int>? userId,
    Expression<String>? payload,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (payload != null) 'payload': payload,
    });
  }

  CachedUserSessionsCompanion copyWith({
    Value<int>? userId,
    Value<String>? payload,
  }) {
    return CachedUserSessionsCompanion(
      userId: userId ?? this.userId,
      payload: payload ?? this.payload,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<int>(userId.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedUserSessionsCompanion(')
          ..write('userId: $userId, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }
}

class $CachedQuestionnairesTable extends CachedQuestionnaires
    with TableInfo<$CachedQuestionnairesTable, CachedQuestionnaire> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedQuestionnairesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<int> userId = GeneratedColumn<int>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assignmentIdMeta = const VerificationMeta(
    'assignmentId',
  );
  @override
  late final GeneratedColumn<int> assignmentId = GeneratedColumn<int>(
    'assignment_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _formIdMeta = const VerificationMeta('formId');
  @override
  late final GeneratedColumn<int> formId = GeneratedColumn<int>(
    'form_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionIdMeta = const VerificationMeta(
    'versionId',
  );
  @override
  late final GeneratedColumn<int> versionId = GeneratedColumn<int>(
    'version_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    assignmentId,
    formId,
    versionId,
    payload,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_questionnaires';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedQuestionnaire> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('assignment_id')) {
      context.handle(
        _assignmentIdMeta,
        assignmentId.isAcceptableOrUnknown(
          data['assignment_id']!,
          _assignmentIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_assignmentIdMeta);
    }
    if (data.containsKey('form_id')) {
      context.handle(
        _formIdMeta,
        formId.isAcceptableOrUnknown(data['form_id']!, _formIdMeta),
      );
    } else if (isInserting) {
      context.missing(_formIdMeta);
    }
    if (data.containsKey('version_id')) {
      context.handle(
        _versionIdMeta,
        versionId.isAcceptableOrUnknown(data['version_id']!, _versionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_versionIdMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {
    userId,
    assignmentId,
    formId,
    versionId,
  };
  @override
  CachedQuestionnaire map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedQuestionnaire(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_id'],
      )!,
      assignmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}assignment_id'],
      )!,
      formId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}form_id'],
      )!,
      versionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version_id'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
    );
  }

  @override
  $CachedQuestionnairesTable createAlias(String alias) {
    return $CachedQuestionnairesTable(attachedDatabase, alias);
  }
}

class CachedQuestionnaire extends DataClass
    implements Insertable<CachedQuestionnaire> {
  final int userId;
  final int assignmentId;
  final int formId;
  final int versionId;
  final String payload;
  const CachedQuestionnaire({
    required this.userId,
    required this.assignmentId,
    required this.formId,
    required this.versionId,
    required this.payload,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<int>(userId);
    map['assignment_id'] = Variable<int>(assignmentId);
    map['form_id'] = Variable<int>(formId);
    map['version_id'] = Variable<int>(versionId);
    map['payload'] = Variable<String>(payload);
    return map;
  }

  CachedQuestionnairesCompanion toCompanion(bool nullToAbsent) {
    return CachedQuestionnairesCompanion(
      userId: Value(userId),
      assignmentId: Value(assignmentId),
      formId: Value(formId),
      versionId: Value(versionId),
      payload: Value(payload),
    );
  }

  factory CachedQuestionnaire.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedQuestionnaire(
      userId: serializer.fromJson<int>(json['userId']),
      assignmentId: serializer.fromJson<int>(json['assignmentId']),
      formId: serializer.fromJson<int>(json['formId']),
      versionId: serializer.fromJson<int>(json['versionId']),
      payload: serializer.fromJson<String>(json['payload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<int>(userId),
      'assignmentId': serializer.toJson<int>(assignmentId),
      'formId': serializer.toJson<int>(formId),
      'versionId': serializer.toJson<int>(versionId),
      'payload': serializer.toJson<String>(payload),
    };
  }

  CachedQuestionnaire copyWith({
    int? userId,
    int? assignmentId,
    int? formId,
    int? versionId,
    String? payload,
  }) => CachedQuestionnaire(
    userId: userId ?? this.userId,
    assignmentId: assignmentId ?? this.assignmentId,
    formId: formId ?? this.formId,
    versionId: versionId ?? this.versionId,
    payload: payload ?? this.payload,
  );
  CachedQuestionnaire copyWithCompanion(CachedQuestionnairesCompanion data) {
    return CachedQuestionnaire(
      userId: data.userId.present ? data.userId.value : this.userId,
      assignmentId: data.assignmentId.present
          ? data.assignmentId.value
          : this.assignmentId,
      formId: data.formId.present ? data.formId.value : this.formId,
      versionId: data.versionId.present ? data.versionId.value : this.versionId,
      payload: data.payload.present ? data.payload.value : this.payload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedQuestionnaire(')
          ..write('userId: $userId, ')
          ..write('assignmentId: $assignmentId, ')
          ..write('formId: $formId, ')
          ..write('versionId: $versionId, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(userId, assignmentId, formId, versionId, payload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedQuestionnaire &&
          other.userId == this.userId &&
          other.assignmentId == this.assignmentId &&
          other.formId == this.formId &&
          other.versionId == this.versionId &&
          other.payload == this.payload);
}

class CachedQuestionnairesCompanion
    extends UpdateCompanion<CachedQuestionnaire> {
  final Value<int> userId;
  final Value<int> assignmentId;
  final Value<int> formId;
  final Value<int> versionId;
  final Value<String> payload;
  final Value<int> rowid;
  const CachedQuestionnairesCompanion({
    this.userId = const Value.absent(),
    this.assignmentId = const Value.absent(),
    this.formId = const Value.absent(),
    this.versionId = const Value.absent(),
    this.payload = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedQuestionnairesCompanion.insert({
    required int userId,
    required int assignmentId,
    required int formId,
    required int versionId,
    required String payload,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       assignmentId = Value(assignmentId),
       formId = Value(formId),
       versionId = Value(versionId),
       payload = Value(payload);
  static Insertable<CachedQuestionnaire> custom({
    Expression<int>? userId,
    Expression<int>? assignmentId,
    Expression<int>? formId,
    Expression<int>? versionId,
    Expression<String>? payload,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (assignmentId != null) 'assignment_id': assignmentId,
      if (formId != null) 'form_id': formId,
      if (versionId != null) 'version_id': versionId,
      if (payload != null) 'payload': payload,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedQuestionnairesCompanion copyWith({
    Value<int>? userId,
    Value<int>? assignmentId,
    Value<int>? formId,
    Value<int>? versionId,
    Value<String>? payload,
    Value<int>? rowid,
  }) {
    return CachedQuestionnairesCompanion(
      userId: userId ?? this.userId,
      assignmentId: assignmentId ?? this.assignmentId,
      formId: formId ?? this.formId,
      versionId: versionId ?? this.versionId,
      payload: payload ?? this.payload,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<int>(userId.value);
    }
    if (assignmentId.present) {
      map['assignment_id'] = Variable<int>(assignmentId.value);
    }
    if (formId.present) {
      map['form_id'] = Variable<int>(formId.value);
    }
    if (versionId.present) {
      map['version_id'] = Variable<int>(versionId.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedQuestionnairesCompanion(')
          ..write('userId: $userId, ')
          ..write('assignmentId: $assignmentId, ')
          ..write('formId: $formId, ')
          ..write('versionId: $versionId, ')
          ..write('payload: $payload, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedInterviewDraftsTable extends CachedInterviewDrafts
    with TableInfo<$CachedInterviewDraftsTable, CachedInterviewDraft> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedInterviewDraftsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<int> userId = GeneratedColumn<int>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assignmentIdMeta = const VerificationMeta(
    'assignmentId',
  );
  @override
  late final GeneratedColumn<int> assignmentId = GeneratedColumn<int>(
    'assignment_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _formIdMeta = const VerificationMeta('formId');
  @override
  late final GeneratedColumn<int> formId = GeneratedColumn<int>(
    'form_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionIdMeta = const VerificationMeta(
    'versionId',
  );
  @override
  late final GeneratedColumn<int> versionId = GeneratedColumn<int>(
    'version_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    assignmentId,
    formId,
    versionId,
    payload,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_interview_drafts';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedInterviewDraft> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('assignment_id')) {
      context.handle(
        _assignmentIdMeta,
        assignmentId.isAcceptableOrUnknown(
          data['assignment_id']!,
          _assignmentIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_assignmentIdMeta);
    }
    if (data.containsKey('form_id')) {
      context.handle(
        _formIdMeta,
        formId.isAcceptableOrUnknown(data['form_id']!, _formIdMeta),
      );
    } else if (isInserting) {
      context.missing(_formIdMeta);
    }
    if (data.containsKey('version_id')) {
      context.handle(
        _versionIdMeta,
        versionId.isAcceptableOrUnknown(data['version_id']!, _versionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_versionIdMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {
    userId,
    assignmentId,
    formId,
    versionId,
  };
  @override
  CachedInterviewDraft map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedInterviewDraft(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_id'],
      )!,
      assignmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}assignment_id'],
      )!,
      formId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}form_id'],
      )!,
      versionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version_id'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
    );
  }

  @override
  $CachedInterviewDraftsTable createAlias(String alias) {
    return $CachedInterviewDraftsTable(attachedDatabase, alias);
  }
}

class CachedInterviewDraft extends DataClass
    implements Insertable<CachedInterviewDraft> {
  final int userId;
  final int assignmentId;
  final int formId;
  final int versionId;
  final String payload;
  const CachedInterviewDraft({
    required this.userId,
    required this.assignmentId,
    required this.formId,
    required this.versionId,
    required this.payload,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<int>(userId);
    map['assignment_id'] = Variable<int>(assignmentId);
    map['form_id'] = Variable<int>(formId);
    map['version_id'] = Variable<int>(versionId);
    map['payload'] = Variable<String>(payload);
    return map;
  }

  CachedInterviewDraftsCompanion toCompanion(bool nullToAbsent) {
    return CachedInterviewDraftsCompanion(
      userId: Value(userId),
      assignmentId: Value(assignmentId),
      formId: Value(formId),
      versionId: Value(versionId),
      payload: Value(payload),
    );
  }

  factory CachedInterviewDraft.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedInterviewDraft(
      userId: serializer.fromJson<int>(json['userId']),
      assignmentId: serializer.fromJson<int>(json['assignmentId']),
      formId: serializer.fromJson<int>(json['formId']),
      versionId: serializer.fromJson<int>(json['versionId']),
      payload: serializer.fromJson<String>(json['payload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<int>(userId),
      'assignmentId': serializer.toJson<int>(assignmentId),
      'formId': serializer.toJson<int>(formId),
      'versionId': serializer.toJson<int>(versionId),
      'payload': serializer.toJson<String>(payload),
    };
  }

  CachedInterviewDraft copyWith({
    int? userId,
    int? assignmentId,
    int? formId,
    int? versionId,
    String? payload,
  }) => CachedInterviewDraft(
    userId: userId ?? this.userId,
    assignmentId: assignmentId ?? this.assignmentId,
    formId: formId ?? this.formId,
    versionId: versionId ?? this.versionId,
    payload: payload ?? this.payload,
  );
  CachedInterviewDraft copyWithCompanion(CachedInterviewDraftsCompanion data) {
    return CachedInterviewDraft(
      userId: data.userId.present ? data.userId.value : this.userId,
      assignmentId: data.assignmentId.present
          ? data.assignmentId.value
          : this.assignmentId,
      formId: data.formId.present ? data.formId.value : this.formId,
      versionId: data.versionId.present ? data.versionId.value : this.versionId,
      payload: data.payload.present ? data.payload.value : this.payload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedInterviewDraft(')
          ..write('userId: $userId, ')
          ..write('assignmentId: $assignmentId, ')
          ..write('formId: $formId, ')
          ..write('versionId: $versionId, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(userId, assignmentId, formId, versionId, payload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedInterviewDraft &&
          other.userId == this.userId &&
          other.assignmentId == this.assignmentId &&
          other.formId == this.formId &&
          other.versionId == this.versionId &&
          other.payload == this.payload);
}

class CachedInterviewDraftsCompanion
    extends UpdateCompanion<CachedInterviewDraft> {
  final Value<int> userId;
  final Value<int> assignmentId;
  final Value<int> formId;
  final Value<int> versionId;
  final Value<String> payload;
  final Value<int> rowid;
  const CachedInterviewDraftsCompanion({
    this.userId = const Value.absent(),
    this.assignmentId = const Value.absent(),
    this.formId = const Value.absent(),
    this.versionId = const Value.absent(),
    this.payload = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedInterviewDraftsCompanion.insert({
    required int userId,
    required int assignmentId,
    required int formId,
    required int versionId,
    required String payload,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       assignmentId = Value(assignmentId),
       formId = Value(formId),
       versionId = Value(versionId),
       payload = Value(payload);
  static Insertable<CachedInterviewDraft> custom({
    Expression<int>? userId,
    Expression<int>? assignmentId,
    Expression<int>? formId,
    Expression<int>? versionId,
    Expression<String>? payload,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (assignmentId != null) 'assignment_id': assignmentId,
      if (formId != null) 'form_id': formId,
      if (versionId != null) 'version_id': versionId,
      if (payload != null) 'payload': payload,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedInterviewDraftsCompanion copyWith({
    Value<int>? userId,
    Value<int>? assignmentId,
    Value<int>? formId,
    Value<int>? versionId,
    Value<String>? payload,
    Value<int>? rowid,
  }) {
    return CachedInterviewDraftsCompanion(
      userId: userId ?? this.userId,
      assignmentId: assignmentId ?? this.assignmentId,
      formId: formId ?? this.formId,
      versionId: versionId ?? this.versionId,
      payload: payload ?? this.payload,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<int>(userId.value);
    }
    if (assignmentId.present) {
      map['assignment_id'] = Variable<int>(assignmentId.value);
    }
    if (formId.present) {
      map['form_id'] = Variable<int>(formId.value);
    }
    if (versionId.present) {
      map['version_id'] = Variable<int>(versionId.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedInterviewDraftsCompanion(')
          ..write('userId: $userId, ')
          ..write('assignmentId: $assignmentId, ')
          ..write('formId: $formId, ')
          ..write('versionId: $versionId, ')
          ..write('payload: $payload, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedSubmissionOutboxTable extends CachedSubmissionOutbox
    with TableInfo<$CachedSubmissionOutboxTable, CachedSubmissionOutboxData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedSubmissionOutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<int> userId = GeneratedColumn<int>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _instanceIdMeta = const VerificationMeta(
    'instanceId',
  );
  @override
  late final GeneratedColumn<String> instanceId = GeneratedColumn<String>(
    'instance_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assignmentIdMeta = const VerificationMeta(
    'assignmentId',
  );
  @override
  late final GeneratedColumn<int> assignmentId = GeneratedColumn<int>(
    'assignment_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _formIdMeta = const VerificationMeta('formId');
  @override
  late final GeneratedColumn<int> formId = GeneratedColumn<int>(
    'form_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionIdMeta = const VerificationMeta(
    'versionId',
  );
  @override
  late final GeneratedColumn<int> versionId = GeneratedColumn<int>(
    'version_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _attemptCountMeta = const VerificationMeta(
    'attemptCount',
  );
  @override
  late final GeneratedColumn<int> attemptCount = GeneratedColumn<int>(
    'attempt_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    instanceId,
    assignmentId,
    formId,
    versionId,
    payload,
    status,
    attemptCount,
    lastError,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_submission_outbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedSubmissionOutboxData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('instance_id')) {
      context.handle(
        _instanceIdMeta,
        instanceId.isAcceptableOrUnknown(data['instance_id']!, _instanceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_instanceIdMeta);
    }
    if (data.containsKey('assignment_id')) {
      context.handle(
        _assignmentIdMeta,
        assignmentId.isAcceptableOrUnknown(
          data['assignment_id']!,
          _assignmentIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_assignmentIdMeta);
    }
    if (data.containsKey('form_id')) {
      context.handle(
        _formIdMeta,
        formId.isAcceptableOrUnknown(data['form_id']!, _formIdMeta),
      );
    } else if (isInserting) {
      context.missing(_formIdMeta);
    }
    if (data.containsKey('version_id')) {
      context.handle(
        _versionIdMeta,
        versionId.isAcceptableOrUnknown(data['version_id']!, _versionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_versionIdMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('attempt_count')) {
      context.handle(
        _attemptCountMeta,
        attemptCount.isAcceptableOrUnknown(
          data['attempt_count']!,
          _attemptCountMeta,
        ),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, instanceId};
  @override
  CachedSubmissionOutboxData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedSubmissionOutboxData(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_id'],
      )!,
      instanceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}instance_id'],
      )!,
      assignmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}assignment_id'],
      )!,
      formId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}form_id'],
      )!,
      versionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version_id'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      attemptCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempt_count'],
      )!,
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $CachedSubmissionOutboxTable createAlias(String alias) {
    return $CachedSubmissionOutboxTable(attachedDatabase, alias);
  }
}

class CachedSubmissionOutboxData extends DataClass
    implements Insertable<CachedSubmissionOutboxData> {
  final int userId;
  final String instanceId;
  final int assignmentId;
  final int formId;
  final int versionId;
  final String payload;
  final String status;
  final int attemptCount;
  final String? lastError;
  final String createdAt;
  const CachedSubmissionOutboxData({
    required this.userId,
    required this.instanceId,
    required this.assignmentId,
    required this.formId,
    required this.versionId,
    required this.payload,
    required this.status,
    required this.attemptCount,
    this.lastError,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<int>(userId);
    map['instance_id'] = Variable<String>(instanceId);
    map['assignment_id'] = Variable<int>(assignmentId);
    map['form_id'] = Variable<int>(formId);
    map['version_id'] = Variable<int>(versionId);
    map['payload'] = Variable<String>(payload);
    map['status'] = Variable<String>(status);
    map['attempt_count'] = Variable<int>(attemptCount);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    map['created_at'] = Variable<String>(createdAt);
    return map;
  }

  CachedSubmissionOutboxCompanion toCompanion(bool nullToAbsent) {
    return CachedSubmissionOutboxCompanion(
      userId: Value(userId),
      instanceId: Value(instanceId),
      assignmentId: Value(assignmentId),
      formId: Value(formId),
      versionId: Value(versionId),
      payload: Value(payload),
      status: Value(status),
      attemptCount: Value(attemptCount),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      createdAt: Value(createdAt),
    );
  }

  factory CachedSubmissionOutboxData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedSubmissionOutboxData(
      userId: serializer.fromJson<int>(json['userId']),
      instanceId: serializer.fromJson<String>(json['instanceId']),
      assignmentId: serializer.fromJson<int>(json['assignmentId']),
      formId: serializer.fromJson<int>(json['formId']),
      versionId: serializer.fromJson<int>(json['versionId']),
      payload: serializer.fromJson<String>(json['payload']),
      status: serializer.fromJson<String>(json['status']),
      attemptCount: serializer.fromJson<int>(json['attemptCount']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<int>(userId),
      'instanceId': serializer.toJson<String>(instanceId),
      'assignmentId': serializer.toJson<int>(assignmentId),
      'formId': serializer.toJson<int>(formId),
      'versionId': serializer.toJson<int>(versionId),
      'payload': serializer.toJson<String>(payload),
      'status': serializer.toJson<String>(status),
      'attemptCount': serializer.toJson<int>(attemptCount),
      'lastError': serializer.toJson<String?>(lastError),
      'createdAt': serializer.toJson<String>(createdAt),
    };
  }

  CachedSubmissionOutboxData copyWith({
    int? userId,
    String? instanceId,
    int? assignmentId,
    int? formId,
    int? versionId,
    String? payload,
    String? status,
    int? attemptCount,
    Value<String?> lastError = const Value.absent(),
    String? createdAt,
  }) => CachedSubmissionOutboxData(
    userId: userId ?? this.userId,
    instanceId: instanceId ?? this.instanceId,
    assignmentId: assignmentId ?? this.assignmentId,
    formId: formId ?? this.formId,
    versionId: versionId ?? this.versionId,
    payload: payload ?? this.payload,
    status: status ?? this.status,
    attemptCount: attemptCount ?? this.attemptCount,
    lastError: lastError.present ? lastError.value : this.lastError,
    createdAt: createdAt ?? this.createdAt,
  );
  CachedSubmissionOutboxData copyWithCompanion(
    CachedSubmissionOutboxCompanion data,
  ) {
    return CachedSubmissionOutboxData(
      userId: data.userId.present ? data.userId.value : this.userId,
      instanceId: data.instanceId.present
          ? data.instanceId.value
          : this.instanceId,
      assignmentId: data.assignmentId.present
          ? data.assignmentId.value
          : this.assignmentId,
      formId: data.formId.present ? data.formId.value : this.formId,
      versionId: data.versionId.present ? data.versionId.value : this.versionId,
      payload: data.payload.present ? data.payload.value : this.payload,
      status: data.status.present ? data.status.value : this.status,
      attemptCount: data.attemptCount.present
          ? data.attemptCount.value
          : this.attemptCount,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedSubmissionOutboxData(')
          ..write('userId: $userId, ')
          ..write('instanceId: $instanceId, ')
          ..write('assignmentId: $assignmentId, ')
          ..write('formId: $formId, ')
          ..write('versionId: $versionId, ')
          ..write('payload: $payload, ')
          ..write('status: $status, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    instanceId,
    assignmentId,
    formId,
    versionId,
    payload,
    status,
    attemptCount,
    lastError,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedSubmissionOutboxData &&
          other.userId == this.userId &&
          other.instanceId == this.instanceId &&
          other.assignmentId == this.assignmentId &&
          other.formId == this.formId &&
          other.versionId == this.versionId &&
          other.payload == this.payload &&
          other.status == this.status &&
          other.attemptCount == this.attemptCount &&
          other.lastError == this.lastError &&
          other.createdAt == this.createdAt);
}

class CachedSubmissionOutboxCompanion
    extends UpdateCompanion<CachedSubmissionOutboxData> {
  final Value<int> userId;
  final Value<String> instanceId;
  final Value<int> assignmentId;
  final Value<int> formId;
  final Value<int> versionId;
  final Value<String> payload;
  final Value<String> status;
  final Value<int> attemptCount;
  final Value<String?> lastError;
  final Value<String> createdAt;
  final Value<int> rowid;
  const CachedSubmissionOutboxCompanion({
    this.userId = const Value.absent(),
    this.instanceId = const Value.absent(),
    this.assignmentId = const Value.absent(),
    this.formId = const Value.absent(),
    this.versionId = const Value.absent(),
    this.payload = const Value.absent(),
    this.status = const Value.absent(),
    this.attemptCount = const Value.absent(),
    this.lastError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedSubmissionOutboxCompanion.insert({
    required int userId,
    required String instanceId,
    required int assignmentId,
    required int formId,
    required int versionId,
    required String payload,
    required String status,
    this.attemptCount = const Value.absent(),
    this.lastError = const Value.absent(),
    required String createdAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       instanceId = Value(instanceId),
       assignmentId = Value(assignmentId),
       formId = Value(formId),
       versionId = Value(versionId),
       payload = Value(payload),
       status = Value(status),
       createdAt = Value(createdAt);
  static Insertable<CachedSubmissionOutboxData> custom({
    Expression<int>? userId,
    Expression<String>? instanceId,
    Expression<int>? assignmentId,
    Expression<int>? formId,
    Expression<int>? versionId,
    Expression<String>? payload,
    Expression<String>? status,
    Expression<int>? attemptCount,
    Expression<String>? lastError,
    Expression<String>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (instanceId != null) 'instance_id': instanceId,
      if (assignmentId != null) 'assignment_id': assignmentId,
      if (formId != null) 'form_id': formId,
      if (versionId != null) 'version_id': versionId,
      if (payload != null) 'payload': payload,
      if (status != null) 'status': status,
      if (attemptCount != null) 'attempt_count': attemptCount,
      if (lastError != null) 'last_error': lastError,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedSubmissionOutboxCompanion copyWith({
    Value<int>? userId,
    Value<String>? instanceId,
    Value<int>? assignmentId,
    Value<int>? formId,
    Value<int>? versionId,
    Value<String>? payload,
    Value<String>? status,
    Value<int>? attemptCount,
    Value<String?>? lastError,
    Value<String>? createdAt,
    Value<int>? rowid,
  }) {
    return CachedSubmissionOutboxCompanion(
      userId: userId ?? this.userId,
      instanceId: instanceId ?? this.instanceId,
      assignmentId: assignmentId ?? this.assignmentId,
      formId: formId ?? this.formId,
      versionId: versionId ?? this.versionId,
      payload: payload ?? this.payload,
      status: status ?? this.status,
      attemptCount: attemptCount ?? this.attemptCount,
      lastError: lastError ?? this.lastError,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<int>(userId.value);
    }
    if (instanceId.present) {
      map['instance_id'] = Variable<String>(instanceId.value);
    }
    if (assignmentId.present) {
      map['assignment_id'] = Variable<int>(assignmentId.value);
    }
    if (formId.present) {
      map['form_id'] = Variable<int>(formId.value);
    }
    if (versionId.present) {
      map['version_id'] = Variable<int>(versionId.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (attemptCount.present) {
      map['attempt_count'] = Variable<int>(attemptCount.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedSubmissionOutboxCompanion(')
          ..write('userId: $userId, ')
          ..write('instanceId: $instanceId, ')
          ..write('assignmentId: $assignmentId, ')
          ..write('formId: $formId, ')
          ..write('versionId: $versionId, ')
          ..write('payload: $payload, ')
          ..write('status: $status, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedSubmittedInterviewsTable extends CachedSubmittedInterviews
    with TableInfo<$CachedSubmittedInterviewsTable, CachedSubmittedInterview> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedSubmittedInterviewsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<int> userId = GeneratedColumn<int>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _instanceIdMeta = const VerificationMeta(
    'instanceId',
  );
  @override
  late final GeneratedColumn<String> instanceId = GeneratedColumn<String>(
    'instance_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverSubmissionIdMeta =
      const VerificationMeta('serverSubmissionId');
  @override
  late final GeneratedColumn<int> serverSubmissionId = GeneratedColumn<int>(
    'server_submission_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assignmentIdMeta = const VerificationMeta(
    'assignmentId',
  );
  @override
  late final GeneratedColumn<int> assignmentId = GeneratedColumn<int>(
    'assignment_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _formIdMeta = const VerificationMeta('formId');
  @override
  late final GeneratedColumn<int> formId = GeneratedColumn<int>(
    'form_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionIdMeta = const VerificationMeta(
    'versionId',
  );
  @override
  late final GeneratedColumn<int> versionId = GeneratedColumn<int>(
    'version_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _answersMeta = const VerificationMeta(
    'answers',
  );
  @override
  late final GeneratedColumn<String> answers = GeneratedColumn<String>(
    'answers',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _acknowledgedAtMeta = const VerificationMeta(
    'acknowledgedAt',
  );
  @override
  late final GeneratedColumn<String> acknowledgedAt = GeneratedColumn<String>(
    'acknowledged_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    instanceId,
    serverSubmissionId,
    assignmentId,
    formId,
    versionId,
    answers,
    acknowledgedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_submitted_interviews';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedSubmittedInterview> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('instance_id')) {
      context.handle(
        _instanceIdMeta,
        instanceId.isAcceptableOrUnknown(data['instance_id']!, _instanceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_instanceIdMeta);
    }
    if (data.containsKey('server_submission_id')) {
      context.handle(
        _serverSubmissionIdMeta,
        serverSubmissionId.isAcceptableOrUnknown(
          data['server_submission_id']!,
          _serverSubmissionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_serverSubmissionIdMeta);
    }
    if (data.containsKey('assignment_id')) {
      context.handle(
        _assignmentIdMeta,
        assignmentId.isAcceptableOrUnknown(
          data['assignment_id']!,
          _assignmentIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_assignmentIdMeta);
    }
    if (data.containsKey('form_id')) {
      context.handle(
        _formIdMeta,
        formId.isAcceptableOrUnknown(data['form_id']!, _formIdMeta),
      );
    } else if (isInserting) {
      context.missing(_formIdMeta);
    }
    if (data.containsKey('version_id')) {
      context.handle(
        _versionIdMeta,
        versionId.isAcceptableOrUnknown(data['version_id']!, _versionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_versionIdMeta);
    }
    if (data.containsKey('answers')) {
      context.handle(
        _answersMeta,
        answers.isAcceptableOrUnknown(data['answers']!, _answersMeta),
      );
    } else if (isInserting) {
      context.missing(_answersMeta);
    }
    if (data.containsKey('acknowledged_at')) {
      context.handle(
        _acknowledgedAtMeta,
        acknowledgedAt.isAcceptableOrUnknown(
          data['acknowledged_at']!,
          _acknowledgedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_acknowledgedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, instanceId};
  @override
  CachedSubmittedInterview map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedSubmittedInterview(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_id'],
      )!,
      instanceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}instance_id'],
      )!,
      serverSubmissionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_submission_id'],
      )!,
      assignmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}assignment_id'],
      )!,
      formId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}form_id'],
      )!,
      versionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version_id'],
      )!,
      answers: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}answers'],
      )!,
      acknowledgedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}acknowledged_at'],
      )!,
    );
  }

  @override
  $CachedSubmittedInterviewsTable createAlias(String alias) {
    return $CachedSubmittedInterviewsTable(attachedDatabase, alias);
  }
}

class CachedSubmittedInterview extends DataClass
    implements Insertable<CachedSubmittedInterview> {
  final int userId;
  final String instanceId;
  final int serverSubmissionId;
  final int assignmentId;
  final int formId;
  final int versionId;
  final String answers;
  final String acknowledgedAt;
  const CachedSubmittedInterview({
    required this.userId,
    required this.instanceId,
    required this.serverSubmissionId,
    required this.assignmentId,
    required this.formId,
    required this.versionId,
    required this.answers,
    required this.acknowledgedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<int>(userId);
    map['instance_id'] = Variable<String>(instanceId);
    map['server_submission_id'] = Variable<int>(serverSubmissionId);
    map['assignment_id'] = Variable<int>(assignmentId);
    map['form_id'] = Variable<int>(formId);
    map['version_id'] = Variable<int>(versionId);
    map['answers'] = Variable<String>(answers);
    map['acknowledged_at'] = Variable<String>(acknowledgedAt);
    return map;
  }

  CachedSubmittedInterviewsCompanion toCompanion(bool nullToAbsent) {
    return CachedSubmittedInterviewsCompanion(
      userId: Value(userId),
      instanceId: Value(instanceId),
      serverSubmissionId: Value(serverSubmissionId),
      assignmentId: Value(assignmentId),
      formId: Value(formId),
      versionId: Value(versionId),
      answers: Value(answers),
      acknowledgedAt: Value(acknowledgedAt),
    );
  }

  factory CachedSubmittedInterview.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedSubmittedInterview(
      userId: serializer.fromJson<int>(json['userId']),
      instanceId: serializer.fromJson<String>(json['instanceId']),
      serverSubmissionId: serializer.fromJson<int>(json['serverSubmissionId']),
      assignmentId: serializer.fromJson<int>(json['assignmentId']),
      formId: serializer.fromJson<int>(json['formId']),
      versionId: serializer.fromJson<int>(json['versionId']),
      answers: serializer.fromJson<String>(json['answers']),
      acknowledgedAt: serializer.fromJson<String>(json['acknowledgedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<int>(userId),
      'instanceId': serializer.toJson<String>(instanceId),
      'serverSubmissionId': serializer.toJson<int>(serverSubmissionId),
      'assignmentId': serializer.toJson<int>(assignmentId),
      'formId': serializer.toJson<int>(formId),
      'versionId': serializer.toJson<int>(versionId),
      'answers': serializer.toJson<String>(answers),
      'acknowledgedAt': serializer.toJson<String>(acknowledgedAt),
    };
  }

  CachedSubmittedInterview copyWith({
    int? userId,
    String? instanceId,
    int? serverSubmissionId,
    int? assignmentId,
    int? formId,
    int? versionId,
    String? answers,
    String? acknowledgedAt,
  }) => CachedSubmittedInterview(
    userId: userId ?? this.userId,
    instanceId: instanceId ?? this.instanceId,
    serverSubmissionId: serverSubmissionId ?? this.serverSubmissionId,
    assignmentId: assignmentId ?? this.assignmentId,
    formId: formId ?? this.formId,
    versionId: versionId ?? this.versionId,
    answers: answers ?? this.answers,
    acknowledgedAt: acknowledgedAt ?? this.acknowledgedAt,
  );
  CachedSubmittedInterview copyWithCompanion(
    CachedSubmittedInterviewsCompanion data,
  ) {
    return CachedSubmittedInterview(
      userId: data.userId.present ? data.userId.value : this.userId,
      instanceId: data.instanceId.present
          ? data.instanceId.value
          : this.instanceId,
      serverSubmissionId: data.serverSubmissionId.present
          ? data.serverSubmissionId.value
          : this.serverSubmissionId,
      assignmentId: data.assignmentId.present
          ? data.assignmentId.value
          : this.assignmentId,
      formId: data.formId.present ? data.formId.value : this.formId,
      versionId: data.versionId.present ? data.versionId.value : this.versionId,
      answers: data.answers.present ? data.answers.value : this.answers,
      acknowledgedAt: data.acknowledgedAt.present
          ? data.acknowledgedAt.value
          : this.acknowledgedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedSubmittedInterview(')
          ..write('userId: $userId, ')
          ..write('instanceId: $instanceId, ')
          ..write('serverSubmissionId: $serverSubmissionId, ')
          ..write('assignmentId: $assignmentId, ')
          ..write('formId: $formId, ')
          ..write('versionId: $versionId, ')
          ..write('answers: $answers, ')
          ..write('acknowledgedAt: $acknowledgedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    instanceId,
    serverSubmissionId,
    assignmentId,
    formId,
    versionId,
    answers,
    acknowledgedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedSubmittedInterview &&
          other.userId == this.userId &&
          other.instanceId == this.instanceId &&
          other.serverSubmissionId == this.serverSubmissionId &&
          other.assignmentId == this.assignmentId &&
          other.formId == this.formId &&
          other.versionId == this.versionId &&
          other.answers == this.answers &&
          other.acknowledgedAt == this.acknowledgedAt);
}

class CachedSubmittedInterviewsCompanion
    extends UpdateCompanion<CachedSubmittedInterview> {
  final Value<int> userId;
  final Value<String> instanceId;
  final Value<int> serverSubmissionId;
  final Value<int> assignmentId;
  final Value<int> formId;
  final Value<int> versionId;
  final Value<String> answers;
  final Value<String> acknowledgedAt;
  final Value<int> rowid;
  const CachedSubmittedInterviewsCompanion({
    this.userId = const Value.absent(),
    this.instanceId = const Value.absent(),
    this.serverSubmissionId = const Value.absent(),
    this.assignmentId = const Value.absent(),
    this.formId = const Value.absent(),
    this.versionId = const Value.absent(),
    this.answers = const Value.absent(),
    this.acknowledgedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedSubmittedInterviewsCompanion.insert({
    required int userId,
    required String instanceId,
    required int serverSubmissionId,
    required int assignmentId,
    required int formId,
    required int versionId,
    required String answers,
    required String acknowledgedAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       instanceId = Value(instanceId),
       serverSubmissionId = Value(serverSubmissionId),
       assignmentId = Value(assignmentId),
       formId = Value(formId),
       versionId = Value(versionId),
       answers = Value(answers),
       acknowledgedAt = Value(acknowledgedAt);
  static Insertable<CachedSubmittedInterview> custom({
    Expression<int>? userId,
    Expression<String>? instanceId,
    Expression<int>? serverSubmissionId,
    Expression<int>? assignmentId,
    Expression<int>? formId,
    Expression<int>? versionId,
    Expression<String>? answers,
    Expression<String>? acknowledgedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (instanceId != null) 'instance_id': instanceId,
      if (serverSubmissionId != null)
        'server_submission_id': serverSubmissionId,
      if (assignmentId != null) 'assignment_id': assignmentId,
      if (formId != null) 'form_id': formId,
      if (versionId != null) 'version_id': versionId,
      if (answers != null) 'answers': answers,
      if (acknowledgedAt != null) 'acknowledged_at': acknowledgedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedSubmittedInterviewsCompanion copyWith({
    Value<int>? userId,
    Value<String>? instanceId,
    Value<int>? serverSubmissionId,
    Value<int>? assignmentId,
    Value<int>? formId,
    Value<int>? versionId,
    Value<String>? answers,
    Value<String>? acknowledgedAt,
    Value<int>? rowid,
  }) {
    return CachedSubmittedInterviewsCompanion(
      userId: userId ?? this.userId,
      instanceId: instanceId ?? this.instanceId,
      serverSubmissionId: serverSubmissionId ?? this.serverSubmissionId,
      assignmentId: assignmentId ?? this.assignmentId,
      formId: formId ?? this.formId,
      versionId: versionId ?? this.versionId,
      answers: answers ?? this.answers,
      acknowledgedAt: acknowledgedAt ?? this.acknowledgedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<int>(userId.value);
    }
    if (instanceId.present) {
      map['instance_id'] = Variable<String>(instanceId.value);
    }
    if (serverSubmissionId.present) {
      map['server_submission_id'] = Variable<int>(serverSubmissionId.value);
    }
    if (assignmentId.present) {
      map['assignment_id'] = Variable<int>(assignmentId.value);
    }
    if (formId.present) {
      map['form_id'] = Variable<int>(formId.value);
    }
    if (versionId.present) {
      map['version_id'] = Variable<int>(versionId.value);
    }
    if (answers.present) {
      map['answers'] = Variable<String>(answers.value);
    }
    if (acknowledgedAt.present) {
      map['acknowledged_at'] = Variable<String>(acknowledgedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedSubmittedInterviewsCompanion(')
          ..write('userId: $userId, ')
          ..write('instanceId: $instanceId, ')
          ..write('serverSubmissionId: $serverSubmissionId, ')
          ..write('assignmentId: $assignmentId, ')
          ..write('formId: $formId, ')
          ..write('versionId: $versionId, ')
          ..write('answers: $answers, ')
          ..write('acknowledgedAt: $acknowledgedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedSubmittedInterviewMediaTable extends CachedSubmittedInterviewMedia
    with
        TableInfo<
          $CachedSubmittedInterviewMediaTable,
          CachedSubmittedInterviewMediaData
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedSubmittedInterviewMediaTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<int> userId = GeneratedColumn<int>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _instanceIdMeta = const VerificationMeta(
    'instanceId',
  );
  @override
  late final GeneratedColumn<String> instanceId = GeneratedColumn<String>(
    'instance_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mediaKeyMeta = const VerificationMeta(
    'mediaKey',
  );
  @override
  late final GeneratedColumn<String> mediaKey = GeneratedColumn<String>(
    'media_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _questionNameMeta = const VerificationMeta(
    'questionName',
  );
  @override
  late final GeneratedColumn<String> questionName = GeneratedColumn<String>(
    'question_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileNameMeta = const VerificationMeta(
    'fileName',
  );
  @override
  late final GeneratedColumn<String> fileName = GeneratedColumn<String>(
    'file_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentTypeMeta = const VerificationMeta(
    'contentType',
  );
  @override
  late final GeneratedColumn<String> contentType = GeneratedColumn<String>(
    'content_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bytesMeta = const VerificationMeta('bytes');
  @override
  late final GeneratedColumn<Uint8List> bytes = GeneratedColumn<Uint8List>(
    'bytes',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sha256Meta = const VerificationMeta('sha256');
  @override
  late final GeneratedColumn<String> sha256 = GeneratedColumn<String>(
    'sha256',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    instanceId,
    mediaKey,
    questionName,
    fileName,
    contentType,
    bytes,
    sha256,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_submitted_interview_media';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedSubmittedInterviewMediaData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('instance_id')) {
      context.handle(
        _instanceIdMeta,
        instanceId.isAcceptableOrUnknown(data['instance_id']!, _instanceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_instanceIdMeta);
    }
    if (data.containsKey('media_key')) {
      context.handle(
        _mediaKeyMeta,
        mediaKey.isAcceptableOrUnknown(data['media_key']!, _mediaKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_mediaKeyMeta);
    }
    if (data.containsKey('question_name')) {
      context.handle(
        _questionNameMeta,
        questionName.isAcceptableOrUnknown(
          data['question_name']!,
          _questionNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_questionNameMeta);
    }
    if (data.containsKey('file_name')) {
      context.handle(
        _fileNameMeta,
        fileName.isAcceptableOrUnknown(data['file_name']!, _fileNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fileNameMeta);
    }
    if (data.containsKey('content_type')) {
      context.handle(
        _contentTypeMeta,
        contentType.isAcceptableOrUnknown(
          data['content_type']!,
          _contentTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_contentTypeMeta);
    }
    if (data.containsKey('bytes')) {
      context.handle(
        _bytesMeta,
        bytes.isAcceptableOrUnknown(data['bytes']!, _bytesMeta),
      );
    } else if (isInserting) {
      context.missing(_bytesMeta);
    }
    if (data.containsKey('sha256')) {
      context.handle(
        _sha256Meta,
        sha256.isAcceptableOrUnknown(data['sha256']!, _sha256Meta),
      );
    } else if (isInserting) {
      context.missing(_sha256Meta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, instanceId, mediaKey};
  @override
  CachedSubmittedInterviewMediaData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedSubmittedInterviewMediaData(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_id'],
      )!,
      instanceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}instance_id'],
      )!,
      mediaKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}media_key'],
      )!,
      questionName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}question_name'],
      )!,
      fileName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_name'],
      )!,
      contentType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_type'],
      )!,
      bytes: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}bytes'],
      )!,
      sha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sha256'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $CachedSubmittedInterviewMediaTable createAlias(String alias) {
    return $CachedSubmittedInterviewMediaTable(attachedDatabase, alias);
  }
}

class CachedSubmittedInterviewMediaData extends DataClass
    implements Insertable<CachedSubmittedInterviewMediaData> {
  final int userId;
  final String instanceId;
  final String mediaKey;
  final String questionName;
  final String fileName;
  final String contentType;
  final Uint8List bytes;
  final String sha256;
  final String createdAt;
  const CachedSubmittedInterviewMediaData({
    required this.userId,
    required this.instanceId,
    required this.mediaKey,
    required this.questionName,
    required this.fileName,
    required this.contentType,
    required this.bytes,
    required this.sha256,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<int>(userId);
    map['instance_id'] = Variable<String>(instanceId);
    map['media_key'] = Variable<String>(mediaKey);
    map['question_name'] = Variable<String>(questionName);
    map['file_name'] = Variable<String>(fileName);
    map['content_type'] = Variable<String>(contentType);
    map['bytes'] = Variable<Uint8List>(bytes);
    map['sha256'] = Variable<String>(sha256);
    map['created_at'] = Variable<String>(createdAt);
    return map;
  }

  CachedSubmittedInterviewMediaCompanion toCompanion(bool nullToAbsent) {
    return CachedSubmittedInterviewMediaCompanion(
      userId: Value(userId),
      instanceId: Value(instanceId),
      mediaKey: Value(mediaKey),
      questionName: Value(questionName),
      fileName: Value(fileName),
      contentType: Value(contentType),
      bytes: Value(bytes),
      sha256: Value(sha256),
      createdAt: Value(createdAt),
    );
  }

  factory CachedSubmittedInterviewMediaData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedSubmittedInterviewMediaData(
      userId: serializer.fromJson<int>(json['userId']),
      instanceId: serializer.fromJson<String>(json['instanceId']),
      mediaKey: serializer.fromJson<String>(json['mediaKey']),
      questionName: serializer.fromJson<String>(json['questionName']),
      fileName: serializer.fromJson<String>(json['fileName']),
      contentType: serializer.fromJson<String>(json['contentType']),
      bytes: serializer.fromJson<Uint8List>(json['bytes']),
      sha256: serializer.fromJson<String>(json['sha256']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<int>(userId),
      'instanceId': serializer.toJson<String>(instanceId),
      'mediaKey': serializer.toJson<String>(mediaKey),
      'questionName': serializer.toJson<String>(questionName),
      'fileName': serializer.toJson<String>(fileName),
      'contentType': serializer.toJson<String>(contentType),
      'bytes': serializer.toJson<Uint8List>(bytes),
      'sha256': serializer.toJson<String>(sha256),
      'createdAt': serializer.toJson<String>(createdAt),
    };
  }

  CachedSubmittedInterviewMediaData copyWith({
    int? userId,
    String? instanceId,
    String? mediaKey,
    String? questionName,
    String? fileName,
    String? contentType,
    Uint8List? bytes,
    String? sha256,
    String? createdAt,
  }) => CachedSubmittedInterviewMediaData(
    userId: userId ?? this.userId,
    instanceId: instanceId ?? this.instanceId,
    mediaKey: mediaKey ?? this.mediaKey,
    questionName: questionName ?? this.questionName,
    fileName: fileName ?? this.fileName,
    contentType: contentType ?? this.contentType,
    bytes: bytes ?? this.bytes,
    sha256: sha256 ?? this.sha256,
    createdAt: createdAt ?? this.createdAt,
  );
  CachedSubmittedInterviewMediaData copyWithCompanion(
    CachedSubmittedInterviewMediaCompanion data,
  ) {
    return CachedSubmittedInterviewMediaData(
      userId: data.userId.present ? data.userId.value : this.userId,
      instanceId: data.instanceId.present
          ? data.instanceId.value
          : this.instanceId,
      mediaKey: data.mediaKey.present ? data.mediaKey.value : this.mediaKey,
      questionName: data.questionName.present
          ? data.questionName.value
          : this.questionName,
      fileName: data.fileName.present ? data.fileName.value : this.fileName,
      contentType: data.contentType.present
          ? data.contentType.value
          : this.contentType,
      bytes: data.bytes.present ? data.bytes.value : this.bytes,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedSubmittedInterviewMediaData(')
          ..write('userId: $userId, ')
          ..write('instanceId: $instanceId, ')
          ..write('mediaKey: $mediaKey, ')
          ..write('questionName: $questionName, ')
          ..write('fileName: $fileName, ')
          ..write('contentType: $contentType, ')
          ..write('bytes: $bytes, ')
          ..write('sha256: $sha256, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    instanceId,
    mediaKey,
    questionName,
    fileName,
    contentType,
    $driftBlobEquality.hash(bytes),
    sha256,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedSubmittedInterviewMediaData &&
          other.userId == this.userId &&
          other.instanceId == this.instanceId &&
          other.mediaKey == this.mediaKey &&
          other.questionName == this.questionName &&
          other.fileName == this.fileName &&
          other.contentType == this.contentType &&
          $driftBlobEquality.equals(other.bytes, this.bytes) &&
          other.sha256 == this.sha256 &&
          other.createdAt == this.createdAt);
}

class CachedSubmittedInterviewMediaCompanion
    extends UpdateCompanion<CachedSubmittedInterviewMediaData> {
  final Value<int> userId;
  final Value<String> instanceId;
  final Value<String> mediaKey;
  final Value<String> questionName;
  final Value<String> fileName;
  final Value<String> contentType;
  final Value<Uint8List> bytes;
  final Value<String> sha256;
  final Value<String> createdAt;
  final Value<int> rowid;
  const CachedSubmittedInterviewMediaCompanion({
    this.userId = const Value.absent(),
    this.instanceId = const Value.absent(),
    this.mediaKey = const Value.absent(),
    this.questionName = const Value.absent(),
    this.fileName = const Value.absent(),
    this.contentType = const Value.absent(),
    this.bytes = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedSubmittedInterviewMediaCompanion.insert({
    required int userId,
    required String instanceId,
    required String mediaKey,
    required String questionName,
    required String fileName,
    required String contentType,
    required Uint8List bytes,
    required String sha256,
    required String createdAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       instanceId = Value(instanceId),
       mediaKey = Value(mediaKey),
       questionName = Value(questionName),
       fileName = Value(fileName),
       contentType = Value(contentType),
       bytes = Value(bytes),
       sha256 = Value(sha256),
       createdAt = Value(createdAt);
  static Insertable<CachedSubmittedInterviewMediaData> custom({
    Expression<int>? userId,
    Expression<String>? instanceId,
    Expression<String>? mediaKey,
    Expression<String>? questionName,
    Expression<String>? fileName,
    Expression<String>? contentType,
    Expression<Uint8List>? bytes,
    Expression<String>? sha256,
    Expression<String>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (instanceId != null) 'instance_id': instanceId,
      if (mediaKey != null) 'media_key': mediaKey,
      if (questionName != null) 'question_name': questionName,
      if (fileName != null) 'file_name': fileName,
      if (contentType != null) 'content_type': contentType,
      if (bytes != null) 'bytes': bytes,
      if (sha256 != null) 'sha256': sha256,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedSubmittedInterviewMediaCompanion copyWith({
    Value<int>? userId,
    Value<String>? instanceId,
    Value<String>? mediaKey,
    Value<String>? questionName,
    Value<String>? fileName,
    Value<String>? contentType,
    Value<Uint8List>? bytes,
    Value<String>? sha256,
    Value<String>? createdAt,
    Value<int>? rowid,
  }) {
    return CachedSubmittedInterviewMediaCompanion(
      userId: userId ?? this.userId,
      instanceId: instanceId ?? this.instanceId,
      mediaKey: mediaKey ?? this.mediaKey,
      questionName: questionName ?? this.questionName,
      fileName: fileName ?? this.fileName,
      contentType: contentType ?? this.contentType,
      bytes: bytes ?? this.bytes,
      sha256: sha256 ?? this.sha256,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<int>(userId.value);
    }
    if (instanceId.present) {
      map['instance_id'] = Variable<String>(instanceId.value);
    }
    if (mediaKey.present) {
      map['media_key'] = Variable<String>(mediaKey.value);
    }
    if (questionName.present) {
      map['question_name'] = Variable<String>(questionName.value);
    }
    if (fileName.present) {
      map['file_name'] = Variable<String>(fileName.value);
    }
    if (contentType.present) {
      map['content_type'] = Variable<String>(contentType.value);
    }
    if (bytes.present) {
      map['bytes'] = Variable<Uint8List>(bytes.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedSubmittedInterviewMediaCompanion(')
          ..write('userId: $userId, ')
          ..write('instanceId: $instanceId, ')
          ..write('mediaKey: $mediaKey, ')
          ..write('questionName: $questionName, ')
          ..write('fileName: $fileName, ')
          ..write('contentType: $contentType, ')
          ..write('bytes: $bytes, ')
          ..write('sha256: $sha256, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedOfflineMediaTable extends CachedOfflineMedia
    with TableInfo<$CachedOfflineMediaTable, CachedOfflineMediaData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedOfflineMediaTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<int> userId = GeneratedColumn<int>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _instanceIdMeta = const VerificationMeta(
    'instanceId',
  );
  @override
  late final GeneratedColumn<String> instanceId = GeneratedColumn<String>(
    'instance_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mediaKeyMeta = const VerificationMeta(
    'mediaKey',
  );
  @override
  late final GeneratedColumn<String> mediaKey = GeneratedColumn<String>(
    'media_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _questionNameMeta = const VerificationMeta(
    'questionName',
  );
  @override
  late final GeneratedColumn<String> questionName = GeneratedColumn<String>(
    'question_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileNameMeta = const VerificationMeta(
    'fileName',
  );
  @override
  late final GeneratedColumn<String> fileName = GeneratedColumn<String>(
    'file_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentTypeMeta = const VerificationMeta(
    'contentType',
  );
  @override
  late final GeneratedColumn<String> contentType = GeneratedColumn<String>(
    'content_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bytesMeta = const VerificationMeta('bytes');
  @override
  late final GeneratedColumn<Uint8List> bytes = GeneratedColumn<Uint8List>(
    'bytes',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sha256Meta = const VerificationMeta('sha256');
  @override
  late final GeneratedColumn<String> sha256 = GeneratedColumn<String>(
    'sha256',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverMediaIdMeta = const VerificationMeta(
    'serverMediaId',
  );
  @override
  late final GeneratedColumn<int> serverMediaId = GeneratedColumn<int>(
    'server_media_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _attemptCountMeta = const VerificationMeta(
    'attemptCount',
  );
  @override
  late final GeneratedColumn<int> attemptCount = GeneratedColumn<int>(
    'attempt_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    instanceId,
    mediaKey,
    questionName,
    fileName,
    contentType,
    bytes,
    sha256,
    serverMediaId,
    attemptCount,
    lastError,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_offline_media';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedOfflineMediaData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('instance_id')) {
      context.handle(
        _instanceIdMeta,
        instanceId.isAcceptableOrUnknown(data['instance_id']!, _instanceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_instanceIdMeta);
    }
    if (data.containsKey('media_key')) {
      context.handle(
        _mediaKeyMeta,
        mediaKey.isAcceptableOrUnknown(data['media_key']!, _mediaKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_mediaKeyMeta);
    }
    if (data.containsKey('question_name')) {
      context.handle(
        _questionNameMeta,
        questionName.isAcceptableOrUnknown(
          data['question_name']!,
          _questionNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_questionNameMeta);
    }
    if (data.containsKey('file_name')) {
      context.handle(
        _fileNameMeta,
        fileName.isAcceptableOrUnknown(data['file_name']!, _fileNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fileNameMeta);
    }
    if (data.containsKey('content_type')) {
      context.handle(
        _contentTypeMeta,
        contentType.isAcceptableOrUnknown(
          data['content_type']!,
          _contentTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_contentTypeMeta);
    }
    if (data.containsKey('bytes')) {
      context.handle(
        _bytesMeta,
        bytes.isAcceptableOrUnknown(data['bytes']!, _bytesMeta),
      );
    } else if (isInserting) {
      context.missing(_bytesMeta);
    }
    if (data.containsKey('sha256')) {
      context.handle(
        _sha256Meta,
        sha256.isAcceptableOrUnknown(data['sha256']!, _sha256Meta),
      );
    } else if (isInserting) {
      context.missing(_sha256Meta);
    }
    if (data.containsKey('server_media_id')) {
      context.handle(
        _serverMediaIdMeta,
        serverMediaId.isAcceptableOrUnknown(
          data['server_media_id']!,
          _serverMediaIdMeta,
        ),
      );
    }
    if (data.containsKey('attempt_count')) {
      context.handle(
        _attemptCountMeta,
        attemptCount.isAcceptableOrUnknown(
          data['attempt_count']!,
          _attemptCountMeta,
        ),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, mediaKey};
  @override
  CachedOfflineMediaData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedOfflineMediaData(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_id'],
      )!,
      instanceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}instance_id'],
      )!,
      mediaKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}media_key'],
      )!,
      questionName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}question_name'],
      )!,
      fileName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_name'],
      )!,
      contentType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_type'],
      )!,
      bytes: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}bytes'],
      )!,
      sha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sha256'],
      )!,
      serverMediaId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_media_id'],
      ),
      attemptCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempt_count'],
      )!,
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $CachedOfflineMediaTable createAlias(String alias) {
    return $CachedOfflineMediaTable(attachedDatabase, alias);
  }
}

class CachedOfflineMediaData extends DataClass
    implements Insertable<CachedOfflineMediaData> {
  final int userId;
  final String instanceId;
  final String mediaKey;
  final String questionName;
  final String fileName;
  final String contentType;
  final Uint8List bytes;
  final String sha256;
  final int? serverMediaId;
  final int attemptCount;
  final String? lastError;
  final String createdAt;
  const CachedOfflineMediaData({
    required this.userId,
    required this.instanceId,
    required this.mediaKey,
    required this.questionName,
    required this.fileName,
    required this.contentType,
    required this.bytes,
    required this.sha256,
    this.serverMediaId,
    required this.attemptCount,
    this.lastError,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<int>(userId);
    map['instance_id'] = Variable<String>(instanceId);
    map['media_key'] = Variable<String>(mediaKey);
    map['question_name'] = Variable<String>(questionName);
    map['file_name'] = Variable<String>(fileName);
    map['content_type'] = Variable<String>(contentType);
    map['bytes'] = Variable<Uint8List>(bytes);
    map['sha256'] = Variable<String>(sha256);
    if (!nullToAbsent || serverMediaId != null) {
      map['server_media_id'] = Variable<int>(serverMediaId);
    }
    map['attempt_count'] = Variable<int>(attemptCount);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    map['created_at'] = Variable<String>(createdAt);
    return map;
  }

  CachedOfflineMediaCompanion toCompanion(bool nullToAbsent) {
    return CachedOfflineMediaCompanion(
      userId: Value(userId),
      instanceId: Value(instanceId),
      mediaKey: Value(mediaKey),
      questionName: Value(questionName),
      fileName: Value(fileName),
      contentType: Value(contentType),
      bytes: Value(bytes),
      sha256: Value(sha256),
      serverMediaId: serverMediaId == null && nullToAbsent
          ? const Value.absent()
          : Value(serverMediaId),
      attemptCount: Value(attemptCount),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      createdAt: Value(createdAt),
    );
  }

  factory CachedOfflineMediaData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedOfflineMediaData(
      userId: serializer.fromJson<int>(json['userId']),
      instanceId: serializer.fromJson<String>(json['instanceId']),
      mediaKey: serializer.fromJson<String>(json['mediaKey']),
      questionName: serializer.fromJson<String>(json['questionName']),
      fileName: serializer.fromJson<String>(json['fileName']),
      contentType: serializer.fromJson<String>(json['contentType']),
      bytes: serializer.fromJson<Uint8List>(json['bytes']),
      sha256: serializer.fromJson<String>(json['sha256']),
      serverMediaId: serializer.fromJson<int?>(json['serverMediaId']),
      attemptCount: serializer.fromJson<int>(json['attemptCount']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<int>(userId),
      'instanceId': serializer.toJson<String>(instanceId),
      'mediaKey': serializer.toJson<String>(mediaKey),
      'questionName': serializer.toJson<String>(questionName),
      'fileName': serializer.toJson<String>(fileName),
      'contentType': serializer.toJson<String>(contentType),
      'bytes': serializer.toJson<Uint8List>(bytes),
      'sha256': serializer.toJson<String>(sha256),
      'serverMediaId': serializer.toJson<int?>(serverMediaId),
      'attemptCount': serializer.toJson<int>(attemptCount),
      'lastError': serializer.toJson<String?>(lastError),
      'createdAt': serializer.toJson<String>(createdAt),
    };
  }

  CachedOfflineMediaData copyWith({
    int? userId,
    String? instanceId,
    String? mediaKey,
    String? questionName,
    String? fileName,
    String? contentType,
    Uint8List? bytes,
    String? sha256,
    Value<int?> serverMediaId = const Value.absent(),
    int? attemptCount,
    Value<String?> lastError = const Value.absent(),
    String? createdAt,
  }) => CachedOfflineMediaData(
    userId: userId ?? this.userId,
    instanceId: instanceId ?? this.instanceId,
    mediaKey: mediaKey ?? this.mediaKey,
    questionName: questionName ?? this.questionName,
    fileName: fileName ?? this.fileName,
    contentType: contentType ?? this.contentType,
    bytes: bytes ?? this.bytes,
    sha256: sha256 ?? this.sha256,
    serverMediaId: serverMediaId.present
        ? serverMediaId.value
        : this.serverMediaId,
    attemptCount: attemptCount ?? this.attemptCount,
    lastError: lastError.present ? lastError.value : this.lastError,
    createdAt: createdAt ?? this.createdAt,
  );
  CachedOfflineMediaData copyWithCompanion(CachedOfflineMediaCompanion data) {
    return CachedOfflineMediaData(
      userId: data.userId.present ? data.userId.value : this.userId,
      instanceId: data.instanceId.present
          ? data.instanceId.value
          : this.instanceId,
      mediaKey: data.mediaKey.present ? data.mediaKey.value : this.mediaKey,
      questionName: data.questionName.present
          ? data.questionName.value
          : this.questionName,
      fileName: data.fileName.present ? data.fileName.value : this.fileName,
      contentType: data.contentType.present
          ? data.contentType.value
          : this.contentType,
      bytes: data.bytes.present ? data.bytes.value : this.bytes,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      serverMediaId: data.serverMediaId.present
          ? data.serverMediaId.value
          : this.serverMediaId,
      attemptCount: data.attemptCount.present
          ? data.attemptCount.value
          : this.attemptCount,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedOfflineMediaData(')
          ..write('userId: $userId, ')
          ..write('instanceId: $instanceId, ')
          ..write('mediaKey: $mediaKey, ')
          ..write('questionName: $questionName, ')
          ..write('fileName: $fileName, ')
          ..write('contentType: $contentType, ')
          ..write('bytes: $bytes, ')
          ..write('sha256: $sha256, ')
          ..write('serverMediaId: $serverMediaId, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    instanceId,
    mediaKey,
    questionName,
    fileName,
    contentType,
    $driftBlobEquality.hash(bytes),
    sha256,
    serverMediaId,
    attemptCount,
    lastError,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedOfflineMediaData &&
          other.userId == this.userId &&
          other.instanceId == this.instanceId &&
          other.mediaKey == this.mediaKey &&
          other.questionName == this.questionName &&
          other.fileName == this.fileName &&
          other.contentType == this.contentType &&
          $driftBlobEquality.equals(other.bytes, this.bytes) &&
          other.sha256 == this.sha256 &&
          other.serverMediaId == this.serverMediaId &&
          other.attemptCount == this.attemptCount &&
          other.lastError == this.lastError &&
          other.createdAt == this.createdAt);
}

class CachedOfflineMediaCompanion
    extends UpdateCompanion<CachedOfflineMediaData> {
  final Value<int> userId;
  final Value<String> instanceId;
  final Value<String> mediaKey;
  final Value<String> questionName;
  final Value<String> fileName;
  final Value<String> contentType;
  final Value<Uint8List> bytes;
  final Value<String> sha256;
  final Value<int?> serverMediaId;
  final Value<int> attemptCount;
  final Value<String?> lastError;
  final Value<String> createdAt;
  final Value<int> rowid;
  const CachedOfflineMediaCompanion({
    this.userId = const Value.absent(),
    this.instanceId = const Value.absent(),
    this.mediaKey = const Value.absent(),
    this.questionName = const Value.absent(),
    this.fileName = const Value.absent(),
    this.contentType = const Value.absent(),
    this.bytes = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.serverMediaId = const Value.absent(),
    this.attemptCount = const Value.absent(),
    this.lastError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedOfflineMediaCompanion.insert({
    required int userId,
    required String instanceId,
    required String mediaKey,
    required String questionName,
    required String fileName,
    required String contentType,
    required Uint8List bytes,
    required String sha256,
    this.serverMediaId = const Value.absent(),
    this.attemptCount = const Value.absent(),
    this.lastError = const Value.absent(),
    required String createdAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       instanceId = Value(instanceId),
       mediaKey = Value(mediaKey),
       questionName = Value(questionName),
       fileName = Value(fileName),
       contentType = Value(contentType),
       bytes = Value(bytes),
       sha256 = Value(sha256),
       createdAt = Value(createdAt);
  static Insertable<CachedOfflineMediaData> custom({
    Expression<int>? userId,
    Expression<String>? instanceId,
    Expression<String>? mediaKey,
    Expression<String>? questionName,
    Expression<String>? fileName,
    Expression<String>? contentType,
    Expression<Uint8List>? bytes,
    Expression<String>? sha256,
    Expression<int>? serverMediaId,
    Expression<int>? attemptCount,
    Expression<String>? lastError,
    Expression<String>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (instanceId != null) 'instance_id': instanceId,
      if (mediaKey != null) 'media_key': mediaKey,
      if (questionName != null) 'question_name': questionName,
      if (fileName != null) 'file_name': fileName,
      if (contentType != null) 'content_type': contentType,
      if (bytes != null) 'bytes': bytes,
      if (sha256 != null) 'sha256': sha256,
      if (serverMediaId != null) 'server_media_id': serverMediaId,
      if (attemptCount != null) 'attempt_count': attemptCount,
      if (lastError != null) 'last_error': lastError,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedOfflineMediaCompanion copyWith({
    Value<int>? userId,
    Value<String>? instanceId,
    Value<String>? mediaKey,
    Value<String>? questionName,
    Value<String>? fileName,
    Value<String>? contentType,
    Value<Uint8List>? bytes,
    Value<String>? sha256,
    Value<int?>? serverMediaId,
    Value<int>? attemptCount,
    Value<String?>? lastError,
    Value<String>? createdAt,
    Value<int>? rowid,
  }) {
    return CachedOfflineMediaCompanion(
      userId: userId ?? this.userId,
      instanceId: instanceId ?? this.instanceId,
      mediaKey: mediaKey ?? this.mediaKey,
      questionName: questionName ?? this.questionName,
      fileName: fileName ?? this.fileName,
      contentType: contentType ?? this.contentType,
      bytes: bytes ?? this.bytes,
      sha256: sha256 ?? this.sha256,
      serverMediaId: serverMediaId ?? this.serverMediaId,
      attemptCount: attemptCount ?? this.attemptCount,
      lastError: lastError ?? this.lastError,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<int>(userId.value);
    }
    if (instanceId.present) {
      map['instance_id'] = Variable<String>(instanceId.value);
    }
    if (mediaKey.present) {
      map['media_key'] = Variable<String>(mediaKey.value);
    }
    if (questionName.present) {
      map['question_name'] = Variable<String>(questionName.value);
    }
    if (fileName.present) {
      map['file_name'] = Variable<String>(fileName.value);
    }
    if (contentType.present) {
      map['content_type'] = Variable<String>(contentType.value);
    }
    if (bytes.present) {
      map['bytes'] = Variable<Uint8List>(bytes.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (serverMediaId.present) {
      map['server_media_id'] = Variable<int>(serverMediaId.value);
    }
    if (attemptCount.present) {
      map['attempt_count'] = Variable<int>(attemptCount.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedOfflineMediaCompanion(')
          ..write('userId: $userId, ')
          ..write('instanceId: $instanceId, ')
          ..write('mediaKey: $mediaKey, ')
          ..write('questionName: $questionName, ')
          ..write('fileName: $fileName, ')
          ..write('contentType: $contentType, ')
          ..write('bytes: $bytes, ')
          ..write('sha256: $sha256, ')
          ..write('serverMediaId: $serverMediaId, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedAudioRecordingChunksTable extends CachedAudioRecordingChunks
    with
        TableInfo<$CachedAudioRecordingChunksTable, CachedAudioRecordingChunk> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedAudioRecordingChunksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<int> userId = GeneratedColumn<int>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _instanceIdMeta = const VerificationMeta(
    'instanceId',
  );
  @override
  late final GeneratedColumn<String> instanceId = GeneratedColumn<String>(
    'instance_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _questionNameMeta = const VerificationMeta(
    'questionName',
  );
  @override
  late final GeneratedColumn<String> questionName = GeneratedColumn<String>(
    'question_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _chunkIndexMeta = const VerificationMeta(
    'chunkIndex',
  );
  @override
  late final GeneratedColumn<int> chunkIndex = GeneratedColumn<int>(
    'chunk_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bytesMeta = const VerificationMeta('bytes');
  @override
  late final GeneratedColumn<Uint8List> bytes = GeneratedColumn<Uint8List>(
    'bytes',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    instanceId,
    questionName,
    chunkIndex,
    bytes,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_audio_recording_chunks';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedAudioRecordingChunk> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('instance_id')) {
      context.handle(
        _instanceIdMeta,
        instanceId.isAcceptableOrUnknown(data['instance_id']!, _instanceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_instanceIdMeta);
    }
    if (data.containsKey('question_name')) {
      context.handle(
        _questionNameMeta,
        questionName.isAcceptableOrUnknown(
          data['question_name']!,
          _questionNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_questionNameMeta);
    }
    if (data.containsKey('chunk_index')) {
      context.handle(
        _chunkIndexMeta,
        chunkIndex.isAcceptableOrUnknown(data['chunk_index']!, _chunkIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_chunkIndexMeta);
    }
    if (data.containsKey('bytes')) {
      context.handle(
        _bytesMeta,
        bytes.isAcceptableOrUnknown(data['bytes']!, _bytesMeta),
      );
    } else if (isInserting) {
      context.missing(_bytesMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {
    userId,
    instanceId,
    questionName,
    chunkIndex,
  };
  @override
  CachedAudioRecordingChunk map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedAudioRecordingChunk(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_id'],
      )!,
      instanceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}instance_id'],
      )!,
      questionName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}question_name'],
      )!,
      chunkIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chunk_index'],
      )!,
      bytes: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}bytes'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $CachedAudioRecordingChunksTable createAlias(String alias) {
    return $CachedAudioRecordingChunksTable(attachedDatabase, alias);
  }
}

class CachedAudioRecordingChunk extends DataClass
    implements Insertable<CachedAudioRecordingChunk> {
  final int userId;
  final String instanceId;
  final String questionName;
  final int chunkIndex;
  final Uint8List bytes;
  final String updatedAt;
  const CachedAudioRecordingChunk({
    required this.userId,
    required this.instanceId,
    required this.questionName,
    required this.chunkIndex,
    required this.bytes,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<int>(userId);
    map['instance_id'] = Variable<String>(instanceId);
    map['question_name'] = Variable<String>(questionName);
    map['chunk_index'] = Variable<int>(chunkIndex);
    map['bytes'] = Variable<Uint8List>(bytes);
    map['updated_at'] = Variable<String>(updatedAt);
    return map;
  }

  CachedAudioRecordingChunksCompanion toCompanion(bool nullToAbsent) {
    return CachedAudioRecordingChunksCompanion(
      userId: Value(userId),
      instanceId: Value(instanceId),
      questionName: Value(questionName),
      chunkIndex: Value(chunkIndex),
      bytes: Value(bytes),
      updatedAt: Value(updatedAt),
    );
  }

  factory CachedAudioRecordingChunk.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedAudioRecordingChunk(
      userId: serializer.fromJson<int>(json['userId']),
      instanceId: serializer.fromJson<String>(json['instanceId']),
      questionName: serializer.fromJson<String>(json['questionName']),
      chunkIndex: serializer.fromJson<int>(json['chunkIndex']),
      bytes: serializer.fromJson<Uint8List>(json['bytes']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<int>(userId),
      'instanceId': serializer.toJson<String>(instanceId),
      'questionName': serializer.toJson<String>(questionName),
      'chunkIndex': serializer.toJson<int>(chunkIndex),
      'bytes': serializer.toJson<Uint8List>(bytes),
      'updatedAt': serializer.toJson<String>(updatedAt),
    };
  }

  CachedAudioRecordingChunk copyWith({
    int? userId,
    String? instanceId,
    String? questionName,
    int? chunkIndex,
    Uint8List? bytes,
    String? updatedAt,
  }) => CachedAudioRecordingChunk(
    userId: userId ?? this.userId,
    instanceId: instanceId ?? this.instanceId,
    questionName: questionName ?? this.questionName,
    chunkIndex: chunkIndex ?? this.chunkIndex,
    bytes: bytes ?? this.bytes,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  CachedAudioRecordingChunk copyWithCompanion(
    CachedAudioRecordingChunksCompanion data,
  ) {
    return CachedAudioRecordingChunk(
      userId: data.userId.present ? data.userId.value : this.userId,
      instanceId: data.instanceId.present
          ? data.instanceId.value
          : this.instanceId,
      questionName: data.questionName.present
          ? data.questionName.value
          : this.questionName,
      chunkIndex: data.chunkIndex.present
          ? data.chunkIndex.value
          : this.chunkIndex,
      bytes: data.bytes.present ? data.bytes.value : this.bytes,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedAudioRecordingChunk(')
          ..write('userId: $userId, ')
          ..write('instanceId: $instanceId, ')
          ..write('questionName: $questionName, ')
          ..write('chunkIndex: $chunkIndex, ')
          ..write('bytes: $bytes, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    instanceId,
    questionName,
    chunkIndex,
    $driftBlobEquality.hash(bytes),
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedAudioRecordingChunk &&
          other.userId == this.userId &&
          other.instanceId == this.instanceId &&
          other.questionName == this.questionName &&
          other.chunkIndex == this.chunkIndex &&
          $driftBlobEquality.equals(other.bytes, this.bytes) &&
          other.updatedAt == this.updatedAt);
}

class CachedAudioRecordingChunksCompanion
    extends UpdateCompanion<CachedAudioRecordingChunk> {
  final Value<int> userId;
  final Value<String> instanceId;
  final Value<String> questionName;
  final Value<int> chunkIndex;
  final Value<Uint8List> bytes;
  final Value<String> updatedAt;
  final Value<int> rowid;
  const CachedAudioRecordingChunksCompanion({
    this.userId = const Value.absent(),
    this.instanceId = const Value.absent(),
    this.questionName = const Value.absent(),
    this.chunkIndex = const Value.absent(),
    this.bytes = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedAudioRecordingChunksCompanion.insert({
    required int userId,
    required String instanceId,
    required String questionName,
    required int chunkIndex,
    required Uint8List bytes,
    required String updatedAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       instanceId = Value(instanceId),
       questionName = Value(questionName),
       chunkIndex = Value(chunkIndex),
       bytes = Value(bytes),
       updatedAt = Value(updatedAt);
  static Insertable<CachedAudioRecordingChunk> custom({
    Expression<int>? userId,
    Expression<String>? instanceId,
    Expression<String>? questionName,
    Expression<int>? chunkIndex,
    Expression<Uint8List>? bytes,
    Expression<String>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (instanceId != null) 'instance_id': instanceId,
      if (questionName != null) 'question_name': questionName,
      if (chunkIndex != null) 'chunk_index': chunkIndex,
      if (bytes != null) 'bytes': bytes,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedAudioRecordingChunksCompanion copyWith({
    Value<int>? userId,
    Value<String>? instanceId,
    Value<String>? questionName,
    Value<int>? chunkIndex,
    Value<Uint8List>? bytes,
    Value<String>? updatedAt,
    Value<int>? rowid,
  }) {
    return CachedAudioRecordingChunksCompanion(
      userId: userId ?? this.userId,
      instanceId: instanceId ?? this.instanceId,
      questionName: questionName ?? this.questionName,
      chunkIndex: chunkIndex ?? this.chunkIndex,
      bytes: bytes ?? this.bytes,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<int>(userId.value);
    }
    if (instanceId.present) {
      map['instance_id'] = Variable<String>(instanceId.value);
    }
    if (questionName.present) {
      map['question_name'] = Variable<String>(questionName.value);
    }
    if (chunkIndex.present) {
      map['chunk_index'] = Variable<int>(chunkIndex.value);
    }
    if (bytes.present) {
      map['bytes'] = Variable<Uint8List>(bytes.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedAudioRecordingChunksCompanion(')
          ..write('userId: $userId, ')
          ..write('instanceId: $instanceId, ')
          ..write('questionName: $questionName, ')
          ..write('chunkIndex: $chunkIndex, ')
          ..write('bytes: $bytes, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedLocationHistoryTable extends CachedLocationHistory
    with TableInfo<$CachedLocationHistoryTable, CachedLocationHistoryData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedLocationHistoryTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<int> userId = GeneratedColumn<int>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _clientIdMeta = const VerificationMeta(
    'clientId',
  );
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
    'client_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _latitudeMeta = const VerificationMeta(
    'latitude',
  );
  @override
  late final GeneratedColumn<double> latitude = GeneratedColumn<double>(
    'latitude',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _longitudeMeta = const VerificationMeta(
    'longitude',
  );
  @override
  late final GeneratedColumn<double> longitude = GeneratedColumn<double>(
    'longitude',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accuracyMeta = const VerificationMeta(
    'accuracy',
  );
  @override
  late final GeneratedColumn<double> accuracy = GeneratedColumn<double>(
    'accuracy',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _batteryMeta = const VerificationMeta(
    'battery',
  );
  @override
  late final GeneratedColumn<int> battery = GeneratedColumn<int>(
    'battery',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _capturedAtMeta = const VerificationMeta(
    'capturedAt',
  );
  @override
  late final GeneratedColumn<String> capturedAt = GeneratedColumn<String>(
    'captured_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assignmentIdMeta = const VerificationMeta(
    'assignmentId',
  );
  @override
  late final GeneratedColumn<int> assignmentId = GeneratedColumn<int>(
    'assignment_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _attemptCountMeta = const VerificationMeta(
    'attemptCount',
  );
  @override
  late final GeneratedColumn<int> attemptCount = GeneratedColumn<int>(
    'attempt_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _queuedAtMeta = const VerificationMeta(
    'queuedAt',
  );
  @override
  late final GeneratedColumn<String> queuedAt = GeneratedColumn<String>(
    'queued_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    clientId,
    latitude,
    longitude,
    accuracy,
    battery,
    capturedAt,
    assignmentId,
    attemptCount,
    lastError,
    queuedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_location_history';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedLocationHistoryData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('client_id')) {
      context.handle(
        _clientIdMeta,
        clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta),
      );
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('latitude')) {
      context.handle(
        _latitudeMeta,
        latitude.isAcceptableOrUnknown(data['latitude']!, _latitudeMeta),
      );
    } else if (isInserting) {
      context.missing(_latitudeMeta);
    }
    if (data.containsKey('longitude')) {
      context.handle(
        _longitudeMeta,
        longitude.isAcceptableOrUnknown(data['longitude']!, _longitudeMeta),
      );
    } else if (isInserting) {
      context.missing(_longitudeMeta);
    }
    if (data.containsKey('accuracy')) {
      context.handle(
        _accuracyMeta,
        accuracy.isAcceptableOrUnknown(data['accuracy']!, _accuracyMeta),
      );
    }
    if (data.containsKey('battery')) {
      context.handle(
        _batteryMeta,
        battery.isAcceptableOrUnknown(data['battery']!, _batteryMeta),
      );
    }
    if (data.containsKey('captured_at')) {
      context.handle(
        _capturedAtMeta,
        capturedAt.isAcceptableOrUnknown(data['captured_at']!, _capturedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_capturedAtMeta);
    }
    if (data.containsKey('assignment_id')) {
      context.handle(
        _assignmentIdMeta,
        assignmentId.isAcceptableOrUnknown(
          data['assignment_id']!,
          _assignmentIdMeta,
        ),
      );
    }
    if (data.containsKey('attempt_count')) {
      context.handle(
        _attemptCountMeta,
        attemptCount.isAcceptableOrUnknown(
          data['attempt_count']!,
          _attemptCountMeta,
        ),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    if (data.containsKey('queued_at')) {
      context.handle(
        _queuedAtMeta,
        queuedAt.isAcceptableOrUnknown(data['queued_at']!, _queuedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_queuedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, clientId};
  @override
  CachedLocationHistoryData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedLocationHistoryData(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_id'],
      )!,
      clientId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}client_id'],
      )!,
      latitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}latitude'],
      )!,
      longitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}longitude'],
      )!,
      accuracy: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}accuracy'],
      ),
      battery: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}battery'],
      ),
      capturedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}captured_at'],
      )!,
      assignmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}assignment_id'],
      ),
      attemptCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempt_count'],
      )!,
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      queuedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}queued_at'],
      )!,
    );
  }

  @override
  $CachedLocationHistoryTable createAlias(String alias) {
    return $CachedLocationHistoryTable(attachedDatabase, alias);
  }
}

class CachedLocationHistoryData extends DataClass
    implements Insertable<CachedLocationHistoryData> {
  final int userId;
  final String clientId;
  final double latitude;
  final double longitude;
  final double? accuracy;
  final int? battery;
  final String capturedAt;
  final int? assignmentId;
  final int attemptCount;
  final String? lastError;
  final String queuedAt;
  const CachedLocationHistoryData({
    required this.userId,
    required this.clientId,
    required this.latitude,
    required this.longitude,
    this.accuracy,
    this.battery,
    required this.capturedAt,
    this.assignmentId,
    required this.attemptCount,
    this.lastError,
    required this.queuedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<int>(userId);
    map['client_id'] = Variable<String>(clientId);
    map['latitude'] = Variable<double>(latitude);
    map['longitude'] = Variable<double>(longitude);
    if (!nullToAbsent || accuracy != null) {
      map['accuracy'] = Variable<double>(accuracy);
    }
    if (!nullToAbsent || battery != null) {
      map['battery'] = Variable<int>(battery);
    }
    map['captured_at'] = Variable<String>(capturedAt);
    if (!nullToAbsent || assignmentId != null) {
      map['assignment_id'] = Variable<int>(assignmentId);
    }
    map['attempt_count'] = Variable<int>(attemptCount);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    map['queued_at'] = Variable<String>(queuedAt);
    return map;
  }

  CachedLocationHistoryCompanion toCompanion(bool nullToAbsent) {
    return CachedLocationHistoryCompanion(
      userId: Value(userId),
      clientId: Value(clientId),
      latitude: Value(latitude),
      longitude: Value(longitude),
      accuracy: accuracy == null && nullToAbsent
          ? const Value.absent()
          : Value(accuracy),
      battery: battery == null && nullToAbsent
          ? const Value.absent()
          : Value(battery),
      capturedAt: Value(capturedAt),
      assignmentId: assignmentId == null && nullToAbsent
          ? const Value.absent()
          : Value(assignmentId),
      attemptCount: Value(attemptCount),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      queuedAt: Value(queuedAt),
    );
  }

  factory CachedLocationHistoryData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedLocationHistoryData(
      userId: serializer.fromJson<int>(json['userId']),
      clientId: serializer.fromJson<String>(json['clientId']),
      latitude: serializer.fromJson<double>(json['latitude']),
      longitude: serializer.fromJson<double>(json['longitude']),
      accuracy: serializer.fromJson<double?>(json['accuracy']),
      battery: serializer.fromJson<int?>(json['battery']),
      capturedAt: serializer.fromJson<String>(json['capturedAt']),
      assignmentId: serializer.fromJson<int?>(json['assignmentId']),
      attemptCount: serializer.fromJson<int>(json['attemptCount']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      queuedAt: serializer.fromJson<String>(json['queuedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<int>(userId),
      'clientId': serializer.toJson<String>(clientId),
      'latitude': serializer.toJson<double>(latitude),
      'longitude': serializer.toJson<double>(longitude),
      'accuracy': serializer.toJson<double?>(accuracy),
      'battery': serializer.toJson<int?>(battery),
      'capturedAt': serializer.toJson<String>(capturedAt),
      'assignmentId': serializer.toJson<int?>(assignmentId),
      'attemptCount': serializer.toJson<int>(attemptCount),
      'lastError': serializer.toJson<String?>(lastError),
      'queuedAt': serializer.toJson<String>(queuedAt),
    };
  }

  CachedLocationHistoryData copyWith({
    int? userId,
    String? clientId,
    double? latitude,
    double? longitude,
    Value<double?> accuracy = const Value.absent(),
    Value<int?> battery = const Value.absent(),
    String? capturedAt,
    Value<int?> assignmentId = const Value.absent(),
    int? attemptCount,
    Value<String?> lastError = const Value.absent(),
    String? queuedAt,
  }) => CachedLocationHistoryData(
    userId: userId ?? this.userId,
    clientId: clientId ?? this.clientId,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    accuracy: accuracy.present ? accuracy.value : this.accuracy,
    battery: battery.present ? battery.value : this.battery,
    capturedAt: capturedAt ?? this.capturedAt,
    assignmentId: assignmentId.present ? assignmentId.value : this.assignmentId,
    attemptCount: attemptCount ?? this.attemptCount,
    lastError: lastError.present ? lastError.value : this.lastError,
    queuedAt: queuedAt ?? this.queuedAt,
  );
  CachedLocationHistoryData copyWithCompanion(
    CachedLocationHistoryCompanion data,
  ) {
    return CachedLocationHistoryData(
      userId: data.userId.present ? data.userId.value : this.userId,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      latitude: data.latitude.present ? data.latitude.value : this.latitude,
      longitude: data.longitude.present ? data.longitude.value : this.longitude,
      accuracy: data.accuracy.present ? data.accuracy.value : this.accuracy,
      battery: data.battery.present ? data.battery.value : this.battery,
      capturedAt: data.capturedAt.present
          ? data.capturedAt.value
          : this.capturedAt,
      assignmentId: data.assignmentId.present
          ? data.assignmentId.value
          : this.assignmentId,
      attemptCount: data.attemptCount.present
          ? data.attemptCount.value
          : this.attemptCount,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      queuedAt: data.queuedAt.present ? data.queuedAt.value : this.queuedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedLocationHistoryData(')
          ..write('userId: $userId, ')
          ..write('clientId: $clientId, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('accuracy: $accuracy, ')
          ..write('battery: $battery, ')
          ..write('capturedAt: $capturedAt, ')
          ..write('assignmentId: $assignmentId, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('lastError: $lastError, ')
          ..write('queuedAt: $queuedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    clientId,
    latitude,
    longitude,
    accuracy,
    battery,
    capturedAt,
    assignmentId,
    attemptCount,
    lastError,
    queuedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedLocationHistoryData &&
          other.userId == this.userId &&
          other.clientId == this.clientId &&
          other.latitude == this.latitude &&
          other.longitude == this.longitude &&
          other.accuracy == this.accuracy &&
          other.battery == this.battery &&
          other.capturedAt == this.capturedAt &&
          other.assignmentId == this.assignmentId &&
          other.attemptCount == this.attemptCount &&
          other.lastError == this.lastError &&
          other.queuedAt == this.queuedAt);
}

class CachedLocationHistoryCompanion
    extends UpdateCompanion<CachedLocationHistoryData> {
  final Value<int> userId;
  final Value<String> clientId;
  final Value<double> latitude;
  final Value<double> longitude;
  final Value<double?> accuracy;
  final Value<int?> battery;
  final Value<String> capturedAt;
  final Value<int?> assignmentId;
  final Value<int> attemptCount;
  final Value<String?> lastError;
  final Value<String> queuedAt;
  final Value<int> rowid;
  const CachedLocationHistoryCompanion({
    this.userId = const Value.absent(),
    this.clientId = const Value.absent(),
    this.latitude = const Value.absent(),
    this.longitude = const Value.absent(),
    this.accuracy = const Value.absent(),
    this.battery = const Value.absent(),
    this.capturedAt = const Value.absent(),
    this.assignmentId = const Value.absent(),
    this.attemptCount = const Value.absent(),
    this.lastError = const Value.absent(),
    this.queuedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedLocationHistoryCompanion.insert({
    required int userId,
    required String clientId,
    required double latitude,
    required double longitude,
    this.accuracy = const Value.absent(),
    this.battery = const Value.absent(),
    required String capturedAt,
    this.assignmentId = const Value.absent(),
    this.attemptCount = const Value.absent(),
    this.lastError = const Value.absent(),
    required String queuedAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       clientId = Value(clientId),
       latitude = Value(latitude),
       longitude = Value(longitude),
       capturedAt = Value(capturedAt),
       queuedAt = Value(queuedAt);
  static Insertable<CachedLocationHistoryData> custom({
    Expression<int>? userId,
    Expression<String>? clientId,
    Expression<double>? latitude,
    Expression<double>? longitude,
    Expression<double>? accuracy,
    Expression<int>? battery,
    Expression<String>? capturedAt,
    Expression<int>? assignmentId,
    Expression<int>? attemptCount,
    Expression<String>? lastError,
    Expression<String>? queuedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (clientId != null) 'client_id': clientId,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (accuracy != null) 'accuracy': accuracy,
      if (battery != null) 'battery': battery,
      if (capturedAt != null) 'captured_at': capturedAt,
      if (assignmentId != null) 'assignment_id': assignmentId,
      if (attemptCount != null) 'attempt_count': attemptCount,
      if (lastError != null) 'last_error': lastError,
      if (queuedAt != null) 'queued_at': queuedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedLocationHistoryCompanion copyWith({
    Value<int>? userId,
    Value<String>? clientId,
    Value<double>? latitude,
    Value<double>? longitude,
    Value<double?>? accuracy,
    Value<int?>? battery,
    Value<String>? capturedAt,
    Value<int?>? assignmentId,
    Value<int>? attemptCount,
    Value<String?>? lastError,
    Value<String>? queuedAt,
    Value<int>? rowid,
  }) {
    return CachedLocationHistoryCompanion(
      userId: userId ?? this.userId,
      clientId: clientId ?? this.clientId,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      accuracy: accuracy ?? this.accuracy,
      battery: battery ?? this.battery,
      capturedAt: capturedAt ?? this.capturedAt,
      assignmentId: assignmentId ?? this.assignmentId,
      attemptCount: attemptCount ?? this.attemptCount,
      lastError: lastError ?? this.lastError,
      queuedAt: queuedAt ?? this.queuedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<int>(userId.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (latitude.present) {
      map['latitude'] = Variable<double>(latitude.value);
    }
    if (longitude.present) {
      map['longitude'] = Variable<double>(longitude.value);
    }
    if (accuracy.present) {
      map['accuracy'] = Variable<double>(accuracy.value);
    }
    if (battery.present) {
      map['battery'] = Variable<int>(battery.value);
    }
    if (capturedAt.present) {
      map['captured_at'] = Variable<String>(capturedAt.value);
    }
    if (assignmentId.present) {
      map['assignment_id'] = Variable<int>(assignmentId.value);
    }
    if (attemptCount.present) {
      map['attempt_count'] = Variable<int>(attemptCount.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (queuedAt.present) {
      map['queued_at'] = Variable<String>(queuedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedLocationHistoryCompanion(')
          ..write('userId: $userId, ')
          ..write('clientId: $clientId, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('accuracy: $accuracy, ')
          ..write('battery: $battery, ')
          ..write('capturedAt: $capturedAt, ')
          ..write('assignmentId: $assignmentId, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('lastError: $lastError, ')
          ..write('queuedAt: $queuedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedIdentityCapturesTable extends CachedIdentityCaptures
    with TableInfo<$CachedIdentityCapturesTable, CachedIdentityCapture> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedIdentityCapturesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<int> userId = GeneratedColumn<int>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _captureKeyMeta = const VerificationMeta(
    'captureKey',
  );
  @override
  late final GeneratedColumn<String> captureKey = GeneratedColumn<String>(
    'capture_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assignmentIdMeta = const VerificationMeta(
    'assignmentId',
  );
  @override
  late final GeneratedColumn<int> assignmentId = GeneratedColumn<int>(
    'assignment_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _latitudeMeta = const VerificationMeta(
    'latitude',
  );
  @override
  late final GeneratedColumn<double> latitude = GeneratedColumn<double>(
    'latitude',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _longitudeMeta = const VerificationMeta(
    'longitude',
  );
  @override
  late final GeneratedColumn<double> longitude = GeneratedColumn<double>(
    'longitude',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accuracyMeta = const VerificationMeta(
    'accuracy',
  );
  @override
  late final GeneratedColumn<double> accuracy = GeneratedColumn<double>(
    'accuracy',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _capturedAtMeta = const VerificationMeta(
    'capturedAt',
  );
  @override
  late final GeneratedColumn<String> capturedAt = GeneratedColumn<String>(
    'captured_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _gpsCapturedAtMeta = const VerificationMeta(
    'gpsCapturedAt',
  );
  @override
  late final GeneratedColumn<String> gpsCapturedAt = GeneratedColumn<String>(
    'gps_captured_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _challengeMeta = const VerificationMeta(
    'challenge',
  );
  @override
  late final GeneratedColumn<String> challenge = GeneratedColumn<String>(
    'challenge',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _consentedAtMeta = const VerificationMeta(
    'consentedAt',
  );
  @override
  late final GeneratedColumn<String> consentedAt = GeneratedColumn<String>(
    'consented_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileNameMeta = const VerificationMeta(
    'fileName',
  );
  @override
  late final GeneratedColumn<String> fileName = GeneratedColumn<String>(
    'file_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentTypeMeta = const VerificationMeta(
    'contentType',
  );
  @override
  late final GeneratedColumn<String> contentType = GeneratedColumn<String>(
    'content_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bytesMeta = const VerificationMeta('bytes');
  @override
  late final GeneratedColumn<Uint8List> bytes = GeneratedColumn<Uint8List>(
    'bytes',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sha256Meta = const VerificationMeta('sha256');
  @override
  late final GeneratedColumn<String> sha256 = GeneratedColumn<String>(
    'sha256',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mediaAssetIdMeta = const VerificationMeta(
    'mediaAssetId',
  );
  @override
  late final GeneratedColumn<int> mediaAssetId = GeneratedColumn<int>(
    'media_asset_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _verificationIdMeta = const VerificationMeta(
    'verificationId',
  );
  @override
  late final GeneratedColumn<int> verificationId = GeneratedColumn<int>(
    'verification_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _attemptCountMeta = const VerificationMeta(
    'attemptCount',
  );
  @override
  late final GeneratedColumn<int> attemptCount = GeneratedColumn<int>(
    'attempt_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    captureKey,
    assignmentId,
    latitude,
    longitude,
    accuracy,
    capturedAt,
    gpsCapturedAt,
    challenge,
    consentedAt,
    fileName,
    contentType,
    bytes,
    sha256,
    mediaAssetId,
    verificationId,
    attemptCount,
    lastError,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_identity_captures';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedIdentityCapture> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('capture_key')) {
      context.handle(
        _captureKeyMeta,
        captureKey.isAcceptableOrUnknown(data['capture_key']!, _captureKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_captureKeyMeta);
    }
    if (data.containsKey('assignment_id')) {
      context.handle(
        _assignmentIdMeta,
        assignmentId.isAcceptableOrUnknown(
          data['assignment_id']!,
          _assignmentIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_assignmentIdMeta);
    }
    if (data.containsKey('latitude')) {
      context.handle(
        _latitudeMeta,
        latitude.isAcceptableOrUnknown(data['latitude']!, _latitudeMeta),
      );
    } else if (isInserting) {
      context.missing(_latitudeMeta);
    }
    if (data.containsKey('longitude')) {
      context.handle(
        _longitudeMeta,
        longitude.isAcceptableOrUnknown(data['longitude']!, _longitudeMeta),
      );
    } else if (isInserting) {
      context.missing(_longitudeMeta);
    }
    if (data.containsKey('accuracy')) {
      context.handle(
        _accuracyMeta,
        accuracy.isAcceptableOrUnknown(data['accuracy']!, _accuracyMeta),
      );
    } else if (isInserting) {
      context.missing(_accuracyMeta);
    }
    if (data.containsKey('captured_at')) {
      context.handle(
        _capturedAtMeta,
        capturedAt.isAcceptableOrUnknown(data['captured_at']!, _capturedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_capturedAtMeta);
    }
    if (data.containsKey('gps_captured_at')) {
      context.handle(
        _gpsCapturedAtMeta,
        gpsCapturedAt.isAcceptableOrUnknown(
          data['gps_captured_at']!,
          _gpsCapturedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_gpsCapturedAtMeta);
    }
    if (data.containsKey('challenge')) {
      context.handle(
        _challengeMeta,
        challenge.isAcceptableOrUnknown(data['challenge']!, _challengeMeta),
      );
    } else if (isInserting) {
      context.missing(_challengeMeta);
    }
    if (data.containsKey('consented_at')) {
      context.handle(
        _consentedAtMeta,
        consentedAt.isAcceptableOrUnknown(
          data['consented_at']!,
          _consentedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_consentedAtMeta);
    }
    if (data.containsKey('file_name')) {
      context.handle(
        _fileNameMeta,
        fileName.isAcceptableOrUnknown(data['file_name']!, _fileNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fileNameMeta);
    }
    if (data.containsKey('content_type')) {
      context.handle(
        _contentTypeMeta,
        contentType.isAcceptableOrUnknown(
          data['content_type']!,
          _contentTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_contentTypeMeta);
    }
    if (data.containsKey('bytes')) {
      context.handle(
        _bytesMeta,
        bytes.isAcceptableOrUnknown(data['bytes']!, _bytesMeta),
      );
    } else if (isInserting) {
      context.missing(_bytesMeta);
    }
    if (data.containsKey('sha256')) {
      context.handle(
        _sha256Meta,
        sha256.isAcceptableOrUnknown(data['sha256']!, _sha256Meta),
      );
    } else if (isInserting) {
      context.missing(_sha256Meta);
    }
    if (data.containsKey('media_asset_id')) {
      context.handle(
        _mediaAssetIdMeta,
        mediaAssetId.isAcceptableOrUnknown(
          data['media_asset_id']!,
          _mediaAssetIdMeta,
        ),
      );
    }
    if (data.containsKey('verification_id')) {
      context.handle(
        _verificationIdMeta,
        verificationId.isAcceptableOrUnknown(
          data['verification_id']!,
          _verificationIdMeta,
        ),
      );
    }
    if (data.containsKey('attempt_count')) {
      context.handle(
        _attemptCountMeta,
        attemptCount.isAcceptableOrUnknown(
          data['attempt_count']!,
          _attemptCountMeta,
        ),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, captureKey};
  @override
  CachedIdentityCapture map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedIdentityCapture(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_id'],
      )!,
      captureKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}capture_key'],
      )!,
      assignmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}assignment_id'],
      )!,
      latitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}latitude'],
      )!,
      longitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}longitude'],
      )!,
      accuracy: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}accuracy'],
      )!,
      capturedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}captured_at'],
      )!,
      gpsCapturedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gps_captured_at'],
      )!,
      challenge: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}challenge'],
      )!,
      consentedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}consented_at'],
      )!,
      fileName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_name'],
      )!,
      contentType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_type'],
      )!,
      bytes: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}bytes'],
      )!,
      sha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sha256'],
      )!,
      mediaAssetId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}media_asset_id'],
      ),
      verificationId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}verification_id'],
      ),
      attemptCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempt_count'],
      )!,
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $CachedIdentityCapturesTable createAlias(String alias) {
    return $CachedIdentityCapturesTable(attachedDatabase, alias);
  }
}

class CachedIdentityCapture extends DataClass
    implements Insertable<CachedIdentityCapture> {
  final int userId;
  final String captureKey;
  final int assignmentId;
  final double latitude;
  final double longitude;
  final double accuracy;
  final String capturedAt;
  final String gpsCapturedAt;
  final String challenge;
  final String consentedAt;
  final String fileName;
  final String contentType;
  final Uint8List bytes;
  final String sha256;
  final int? mediaAssetId;
  final int? verificationId;
  final int attemptCount;
  final String? lastError;
  final String createdAt;
  const CachedIdentityCapture({
    required this.userId,
    required this.captureKey,
    required this.assignmentId,
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.capturedAt,
    required this.gpsCapturedAt,
    required this.challenge,
    required this.consentedAt,
    required this.fileName,
    required this.contentType,
    required this.bytes,
    required this.sha256,
    this.mediaAssetId,
    this.verificationId,
    required this.attemptCount,
    this.lastError,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<int>(userId);
    map['capture_key'] = Variable<String>(captureKey);
    map['assignment_id'] = Variable<int>(assignmentId);
    map['latitude'] = Variable<double>(latitude);
    map['longitude'] = Variable<double>(longitude);
    map['accuracy'] = Variable<double>(accuracy);
    map['captured_at'] = Variable<String>(capturedAt);
    map['gps_captured_at'] = Variable<String>(gpsCapturedAt);
    map['challenge'] = Variable<String>(challenge);
    map['consented_at'] = Variable<String>(consentedAt);
    map['file_name'] = Variable<String>(fileName);
    map['content_type'] = Variable<String>(contentType);
    map['bytes'] = Variable<Uint8List>(bytes);
    map['sha256'] = Variable<String>(sha256);
    if (!nullToAbsent || mediaAssetId != null) {
      map['media_asset_id'] = Variable<int>(mediaAssetId);
    }
    if (!nullToAbsent || verificationId != null) {
      map['verification_id'] = Variable<int>(verificationId);
    }
    map['attempt_count'] = Variable<int>(attemptCount);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    map['created_at'] = Variable<String>(createdAt);
    return map;
  }

  CachedIdentityCapturesCompanion toCompanion(bool nullToAbsent) {
    return CachedIdentityCapturesCompanion(
      userId: Value(userId),
      captureKey: Value(captureKey),
      assignmentId: Value(assignmentId),
      latitude: Value(latitude),
      longitude: Value(longitude),
      accuracy: Value(accuracy),
      capturedAt: Value(capturedAt),
      gpsCapturedAt: Value(gpsCapturedAt),
      challenge: Value(challenge),
      consentedAt: Value(consentedAt),
      fileName: Value(fileName),
      contentType: Value(contentType),
      bytes: Value(bytes),
      sha256: Value(sha256),
      mediaAssetId: mediaAssetId == null && nullToAbsent
          ? const Value.absent()
          : Value(mediaAssetId),
      verificationId: verificationId == null && nullToAbsent
          ? const Value.absent()
          : Value(verificationId),
      attemptCount: Value(attemptCount),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      createdAt: Value(createdAt),
    );
  }

  factory CachedIdentityCapture.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedIdentityCapture(
      userId: serializer.fromJson<int>(json['userId']),
      captureKey: serializer.fromJson<String>(json['captureKey']),
      assignmentId: serializer.fromJson<int>(json['assignmentId']),
      latitude: serializer.fromJson<double>(json['latitude']),
      longitude: serializer.fromJson<double>(json['longitude']),
      accuracy: serializer.fromJson<double>(json['accuracy']),
      capturedAt: serializer.fromJson<String>(json['capturedAt']),
      gpsCapturedAt: serializer.fromJson<String>(json['gpsCapturedAt']),
      challenge: serializer.fromJson<String>(json['challenge']),
      consentedAt: serializer.fromJson<String>(json['consentedAt']),
      fileName: serializer.fromJson<String>(json['fileName']),
      contentType: serializer.fromJson<String>(json['contentType']),
      bytes: serializer.fromJson<Uint8List>(json['bytes']),
      sha256: serializer.fromJson<String>(json['sha256']),
      mediaAssetId: serializer.fromJson<int?>(json['mediaAssetId']),
      verificationId: serializer.fromJson<int?>(json['verificationId']),
      attemptCount: serializer.fromJson<int>(json['attemptCount']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<int>(userId),
      'captureKey': serializer.toJson<String>(captureKey),
      'assignmentId': serializer.toJson<int>(assignmentId),
      'latitude': serializer.toJson<double>(latitude),
      'longitude': serializer.toJson<double>(longitude),
      'accuracy': serializer.toJson<double>(accuracy),
      'capturedAt': serializer.toJson<String>(capturedAt),
      'gpsCapturedAt': serializer.toJson<String>(gpsCapturedAt),
      'challenge': serializer.toJson<String>(challenge),
      'consentedAt': serializer.toJson<String>(consentedAt),
      'fileName': serializer.toJson<String>(fileName),
      'contentType': serializer.toJson<String>(contentType),
      'bytes': serializer.toJson<Uint8List>(bytes),
      'sha256': serializer.toJson<String>(sha256),
      'mediaAssetId': serializer.toJson<int?>(mediaAssetId),
      'verificationId': serializer.toJson<int?>(verificationId),
      'attemptCount': serializer.toJson<int>(attemptCount),
      'lastError': serializer.toJson<String?>(lastError),
      'createdAt': serializer.toJson<String>(createdAt),
    };
  }

  CachedIdentityCapture copyWith({
    int? userId,
    String? captureKey,
    int? assignmentId,
    double? latitude,
    double? longitude,
    double? accuracy,
    String? capturedAt,
    String? gpsCapturedAt,
    String? challenge,
    String? consentedAt,
    String? fileName,
    String? contentType,
    Uint8List? bytes,
    String? sha256,
    Value<int?> mediaAssetId = const Value.absent(),
    Value<int?> verificationId = const Value.absent(),
    int? attemptCount,
    Value<String?> lastError = const Value.absent(),
    String? createdAt,
  }) => CachedIdentityCapture(
    userId: userId ?? this.userId,
    captureKey: captureKey ?? this.captureKey,
    assignmentId: assignmentId ?? this.assignmentId,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    accuracy: accuracy ?? this.accuracy,
    capturedAt: capturedAt ?? this.capturedAt,
    gpsCapturedAt: gpsCapturedAt ?? this.gpsCapturedAt,
    challenge: challenge ?? this.challenge,
    consentedAt: consentedAt ?? this.consentedAt,
    fileName: fileName ?? this.fileName,
    contentType: contentType ?? this.contentType,
    bytes: bytes ?? this.bytes,
    sha256: sha256 ?? this.sha256,
    mediaAssetId: mediaAssetId.present ? mediaAssetId.value : this.mediaAssetId,
    verificationId: verificationId.present
        ? verificationId.value
        : this.verificationId,
    attemptCount: attemptCount ?? this.attemptCount,
    lastError: lastError.present ? lastError.value : this.lastError,
    createdAt: createdAt ?? this.createdAt,
  );
  CachedIdentityCapture copyWithCompanion(
    CachedIdentityCapturesCompanion data,
  ) {
    return CachedIdentityCapture(
      userId: data.userId.present ? data.userId.value : this.userId,
      captureKey: data.captureKey.present
          ? data.captureKey.value
          : this.captureKey,
      assignmentId: data.assignmentId.present
          ? data.assignmentId.value
          : this.assignmentId,
      latitude: data.latitude.present ? data.latitude.value : this.latitude,
      longitude: data.longitude.present ? data.longitude.value : this.longitude,
      accuracy: data.accuracy.present ? data.accuracy.value : this.accuracy,
      capturedAt: data.capturedAt.present
          ? data.capturedAt.value
          : this.capturedAt,
      gpsCapturedAt: data.gpsCapturedAt.present
          ? data.gpsCapturedAt.value
          : this.gpsCapturedAt,
      challenge: data.challenge.present ? data.challenge.value : this.challenge,
      consentedAt: data.consentedAt.present
          ? data.consentedAt.value
          : this.consentedAt,
      fileName: data.fileName.present ? data.fileName.value : this.fileName,
      contentType: data.contentType.present
          ? data.contentType.value
          : this.contentType,
      bytes: data.bytes.present ? data.bytes.value : this.bytes,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      mediaAssetId: data.mediaAssetId.present
          ? data.mediaAssetId.value
          : this.mediaAssetId,
      verificationId: data.verificationId.present
          ? data.verificationId.value
          : this.verificationId,
      attemptCount: data.attemptCount.present
          ? data.attemptCount.value
          : this.attemptCount,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedIdentityCapture(')
          ..write('userId: $userId, ')
          ..write('captureKey: $captureKey, ')
          ..write('assignmentId: $assignmentId, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('accuracy: $accuracy, ')
          ..write('capturedAt: $capturedAt, ')
          ..write('gpsCapturedAt: $gpsCapturedAt, ')
          ..write('challenge: $challenge, ')
          ..write('consentedAt: $consentedAt, ')
          ..write('fileName: $fileName, ')
          ..write('contentType: $contentType, ')
          ..write('bytes: $bytes, ')
          ..write('sha256: $sha256, ')
          ..write('mediaAssetId: $mediaAssetId, ')
          ..write('verificationId: $verificationId, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    captureKey,
    assignmentId,
    latitude,
    longitude,
    accuracy,
    capturedAt,
    gpsCapturedAt,
    challenge,
    consentedAt,
    fileName,
    contentType,
    $driftBlobEquality.hash(bytes),
    sha256,
    mediaAssetId,
    verificationId,
    attemptCount,
    lastError,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedIdentityCapture &&
          other.userId == this.userId &&
          other.captureKey == this.captureKey &&
          other.assignmentId == this.assignmentId &&
          other.latitude == this.latitude &&
          other.longitude == this.longitude &&
          other.accuracy == this.accuracy &&
          other.capturedAt == this.capturedAt &&
          other.gpsCapturedAt == this.gpsCapturedAt &&
          other.challenge == this.challenge &&
          other.consentedAt == this.consentedAt &&
          other.fileName == this.fileName &&
          other.contentType == this.contentType &&
          $driftBlobEquality.equals(other.bytes, this.bytes) &&
          other.sha256 == this.sha256 &&
          other.mediaAssetId == this.mediaAssetId &&
          other.verificationId == this.verificationId &&
          other.attemptCount == this.attemptCount &&
          other.lastError == this.lastError &&
          other.createdAt == this.createdAt);
}

class CachedIdentityCapturesCompanion
    extends UpdateCompanion<CachedIdentityCapture> {
  final Value<int> userId;
  final Value<String> captureKey;
  final Value<int> assignmentId;
  final Value<double> latitude;
  final Value<double> longitude;
  final Value<double> accuracy;
  final Value<String> capturedAt;
  final Value<String> gpsCapturedAt;
  final Value<String> challenge;
  final Value<String> consentedAt;
  final Value<String> fileName;
  final Value<String> contentType;
  final Value<Uint8List> bytes;
  final Value<String> sha256;
  final Value<int?> mediaAssetId;
  final Value<int?> verificationId;
  final Value<int> attemptCount;
  final Value<String?> lastError;
  final Value<String> createdAt;
  final Value<int> rowid;
  const CachedIdentityCapturesCompanion({
    this.userId = const Value.absent(),
    this.captureKey = const Value.absent(),
    this.assignmentId = const Value.absent(),
    this.latitude = const Value.absent(),
    this.longitude = const Value.absent(),
    this.accuracy = const Value.absent(),
    this.capturedAt = const Value.absent(),
    this.gpsCapturedAt = const Value.absent(),
    this.challenge = const Value.absent(),
    this.consentedAt = const Value.absent(),
    this.fileName = const Value.absent(),
    this.contentType = const Value.absent(),
    this.bytes = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.mediaAssetId = const Value.absent(),
    this.verificationId = const Value.absent(),
    this.attemptCount = const Value.absent(),
    this.lastError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedIdentityCapturesCompanion.insert({
    required int userId,
    required String captureKey,
    required int assignmentId,
    required double latitude,
    required double longitude,
    required double accuracy,
    required String capturedAt,
    required String gpsCapturedAt,
    required String challenge,
    required String consentedAt,
    required String fileName,
    required String contentType,
    required Uint8List bytes,
    required String sha256,
    this.mediaAssetId = const Value.absent(),
    this.verificationId = const Value.absent(),
    this.attemptCount = const Value.absent(),
    this.lastError = const Value.absent(),
    required String createdAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       captureKey = Value(captureKey),
       assignmentId = Value(assignmentId),
       latitude = Value(latitude),
       longitude = Value(longitude),
       accuracy = Value(accuracy),
       capturedAt = Value(capturedAt),
       gpsCapturedAt = Value(gpsCapturedAt),
       challenge = Value(challenge),
       consentedAt = Value(consentedAt),
       fileName = Value(fileName),
       contentType = Value(contentType),
       bytes = Value(bytes),
       sha256 = Value(sha256),
       createdAt = Value(createdAt);
  static Insertable<CachedIdentityCapture> custom({
    Expression<int>? userId,
    Expression<String>? captureKey,
    Expression<int>? assignmentId,
    Expression<double>? latitude,
    Expression<double>? longitude,
    Expression<double>? accuracy,
    Expression<String>? capturedAt,
    Expression<String>? gpsCapturedAt,
    Expression<String>? challenge,
    Expression<String>? consentedAt,
    Expression<String>? fileName,
    Expression<String>? contentType,
    Expression<Uint8List>? bytes,
    Expression<String>? sha256,
    Expression<int>? mediaAssetId,
    Expression<int>? verificationId,
    Expression<int>? attemptCount,
    Expression<String>? lastError,
    Expression<String>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (captureKey != null) 'capture_key': captureKey,
      if (assignmentId != null) 'assignment_id': assignmentId,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (accuracy != null) 'accuracy': accuracy,
      if (capturedAt != null) 'captured_at': capturedAt,
      if (gpsCapturedAt != null) 'gps_captured_at': gpsCapturedAt,
      if (challenge != null) 'challenge': challenge,
      if (consentedAt != null) 'consented_at': consentedAt,
      if (fileName != null) 'file_name': fileName,
      if (contentType != null) 'content_type': contentType,
      if (bytes != null) 'bytes': bytes,
      if (sha256 != null) 'sha256': sha256,
      if (mediaAssetId != null) 'media_asset_id': mediaAssetId,
      if (verificationId != null) 'verification_id': verificationId,
      if (attemptCount != null) 'attempt_count': attemptCount,
      if (lastError != null) 'last_error': lastError,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedIdentityCapturesCompanion copyWith({
    Value<int>? userId,
    Value<String>? captureKey,
    Value<int>? assignmentId,
    Value<double>? latitude,
    Value<double>? longitude,
    Value<double>? accuracy,
    Value<String>? capturedAt,
    Value<String>? gpsCapturedAt,
    Value<String>? challenge,
    Value<String>? consentedAt,
    Value<String>? fileName,
    Value<String>? contentType,
    Value<Uint8List>? bytes,
    Value<String>? sha256,
    Value<int?>? mediaAssetId,
    Value<int?>? verificationId,
    Value<int>? attemptCount,
    Value<String?>? lastError,
    Value<String>? createdAt,
    Value<int>? rowid,
  }) {
    return CachedIdentityCapturesCompanion(
      userId: userId ?? this.userId,
      captureKey: captureKey ?? this.captureKey,
      assignmentId: assignmentId ?? this.assignmentId,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      accuracy: accuracy ?? this.accuracy,
      capturedAt: capturedAt ?? this.capturedAt,
      gpsCapturedAt: gpsCapturedAt ?? this.gpsCapturedAt,
      challenge: challenge ?? this.challenge,
      consentedAt: consentedAt ?? this.consentedAt,
      fileName: fileName ?? this.fileName,
      contentType: contentType ?? this.contentType,
      bytes: bytes ?? this.bytes,
      sha256: sha256 ?? this.sha256,
      mediaAssetId: mediaAssetId ?? this.mediaAssetId,
      verificationId: verificationId ?? this.verificationId,
      attemptCount: attemptCount ?? this.attemptCount,
      lastError: lastError ?? this.lastError,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<int>(userId.value);
    }
    if (captureKey.present) {
      map['capture_key'] = Variable<String>(captureKey.value);
    }
    if (assignmentId.present) {
      map['assignment_id'] = Variable<int>(assignmentId.value);
    }
    if (latitude.present) {
      map['latitude'] = Variable<double>(latitude.value);
    }
    if (longitude.present) {
      map['longitude'] = Variable<double>(longitude.value);
    }
    if (accuracy.present) {
      map['accuracy'] = Variable<double>(accuracy.value);
    }
    if (capturedAt.present) {
      map['captured_at'] = Variable<String>(capturedAt.value);
    }
    if (gpsCapturedAt.present) {
      map['gps_captured_at'] = Variable<String>(gpsCapturedAt.value);
    }
    if (challenge.present) {
      map['challenge'] = Variable<String>(challenge.value);
    }
    if (consentedAt.present) {
      map['consented_at'] = Variable<String>(consentedAt.value);
    }
    if (fileName.present) {
      map['file_name'] = Variable<String>(fileName.value);
    }
    if (contentType.present) {
      map['content_type'] = Variable<String>(contentType.value);
    }
    if (bytes.present) {
      map['bytes'] = Variable<Uint8List>(bytes.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (mediaAssetId.present) {
      map['media_asset_id'] = Variable<int>(mediaAssetId.value);
    }
    if (verificationId.present) {
      map['verification_id'] = Variable<int>(verificationId.value);
    }
    if (attemptCount.present) {
      map['attempt_count'] = Variable<int>(attemptCount.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedIdentityCapturesCompanion(')
          ..write('userId: $userId, ')
          ..write('captureKey: $captureKey, ')
          ..write('assignmentId: $assignmentId, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('accuracy: $accuracy, ')
          ..write('capturedAt: $capturedAt, ')
          ..write('gpsCapturedAt: $gpsCapturedAt, ')
          ..write('challenge: $challenge, ')
          ..write('consentedAt: $consentedAt, ')
          ..write('fileName: $fileName, ')
          ..write('contentType: $contentType, ')
          ..write('bytes: $bytes, ')
          ..write('sha256: $sha256, ')
          ..write('mediaAssetId: $mediaAssetId, ')
          ..write('verificationId: $verificationId, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedMessengerThreadsTable extends CachedMessengerThreads
    with TableInfo<$CachedMessengerThreadsTable, CachedMessengerThread> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedMessengerThreadsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<int> userId = GeneratedColumn<int>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _threadIdMeta = const VerificationMeta(
    'threadId',
  );
  @override
  late final GeneratedColumn<int> threadId = GeneratedColumn<int>(
    'thread_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [userId, threadId, payload];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_messenger_threads';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedMessengerThread> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('thread_id')) {
      context.handle(
        _threadIdMeta,
        threadId.isAcceptableOrUnknown(data['thread_id']!, _threadIdMeta),
      );
    } else if (isInserting) {
      context.missing(_threadIdMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, threadId};
  @override
  CachedMessengerThread map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedMessengerThread(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_id'],
      )!,
      threadId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}thread_id'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
    );
  }

  @override
  $CachedMessengerThreadsTable createAlias(String alias) {
    return $CachedMessengerThreadsTable(attachedDatabase, alias);
  }
}

class CachedMessengerThread extends DataClass
    implements Insertable<CachedMessengerThread> {
  final int userId;
  final int threadId;
  final String payload;
  const CachedMessengerThread({
    required this.userId,
    required this.threadId,
    required this.payload,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<int>(userId);
    map['thread_id'] = Variable<int>(threadId);
    map['payload'] = Variable<String>(payload);
    return map;
  }

  CachedMessengerThreadsCompanion toCompanion(bool nullToAbsent) {
    return CachedMessengerThreadsCompanion(
      userId: Value(userId),
      threadId: Value(threadId),
      payload: Value(payload),
    );
  }

  factory CachedMessengerThread.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedMessengerThread(
      userId: serializer.fromJson<int>(json['userId']),
      threadId: serializer.fromJson<int>(json['threadId']),
      payload: serializer.fromJson<String>(json['payload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<int>(userId),
      'threadId': serializer.toJson<int>(threadId),
      'payload': serializer.toJson<String>(payload),
    };
  }

  CachedMessengerThread copyWith({
    int? userId,
    int? threadId,
    String? payload,
  }) => CachedMessengerThread(
    userId: userId ?? this.userId,
    threadId: threadId ?? this.threadId,
    payload: payload ?? this.payload,
  );
  CachedMessengerThread copyWithCompanion(
    CachedMessengerThreadsCompanion data,
  ) {
    return CachedMessengerThread(
      userId: data.userId.present ? data.userId.value : this.userId,
      threadId: data.threadId.present ? data.threadId.value : this.threadId,
      payload: data.payload.present ? data.payload.value : this.payload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedMessengerThread(')
          ..write('userId: $userId, ')
          ..write('threadId: $threadId, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(userId, threadId, payload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedMessengerThread &&
          other.userId == this.userId &&
          other.threadId == this.threadId &&
          other.payload == this.payload);
}

class CachedMessengerThreadsCompanion
    extends UpdateCompanion<CachedMessengerThread> {
  final Value<int> userId;
  final Value<int> threadId;
  final Value<String> payload;
  final Value<int> rowid;
  const CachedMessengerThreadsCompanion({
    this.userId = const Value.absent(),
    this.threadId = const Value.absent(),
    this.payload = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedMessengerThreadsCompanion.insert({
    required int userId,
    required int threadId,
    required String payload,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       threadId = Value(threadId),
       payload = Value(payload);
  static Insertable<CachedMessengerThread> custom({
    Expression<int>? userId,
    Expression<int>? threadId,
    Expression<String>? payload,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (threadId != null) 'thread_id': threadId,
      if (payload != null) 'payload': payload,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedMessengerThreadsCompanion copyWith({
    Value<int>? userId,
    Value<int>? threadId,
    Value<String>? payload,
    Value<int>? rowid,
  }) {
    return CachedMessengerThreadsCompanion(
      userId: userId ?? this.userId,
      threadId: threadId ?? this.threadId,
      payload: payload ?? this.payload,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<int>(userId.value);
    }
    if (threadId.present) {
      map['thread_id'] = Variable<int>(threadId.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedMessengerThreadsCompanion(')
          ..write('userId: $userId, ')
          ..write('threadId: $threadId, ')
          ..write('payload: $payload, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedMessengerMessagesTable extends CachedMessengerMessages
    with TableInfo<$CachedMessengerMessagesTable, CachedMessengerMessage> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedMessengerMessagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<int> userId = GeneratedColumn<int>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _threadIdMeta = const VerificationMeta(
    'threadId',
  );
  @override
  late final GeneratedColumn<int> threadId = GeneratedColumn<int>(
    'thread_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _clientIdMeta = const VerificationMeta(
    'clientId',
  );
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
    'client_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _photoBytesMeta = const VerificationMeta(
    'photoBytes',
  );
  @override
  late final GeneratedColumn<Uint8List> photoBytes = GeneratedColumn<Uint8List>(
    'photo_bytes',
    aliasedName,
    true,
    type: DriftSqlType.blob,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _photoMimeMeta = const VerificationMeta(
    'photoMime',
  );
  @override
  late final GeneratedColumn<String> photoMime = GeneratedColumn<String>(
    'photo_mime',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pendingMeta = const VerificationMeta(
    'pending',
  );
  @override
  late final GeneratedColumn<bool> pending = GeneratedColumn<bool>(
    'pending',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("pending" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    userId,
    threadId,
    clientId,
    payload,
    photoBytes,
    photoMime,
    pending,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_messenger_messages';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedMessengerMessage> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('thread_id')) {
      context.handle(
        _threadIdMeta,
        threadId.isAcceptableOrUnknown(data['thread_id']!, _threadIdMeta),
      );
    } else if (isInserting) {
      context.missing(_threadIdMeta);
    }
    if (data.containsKey('client_id')) {
      context.handle(
        _clientIdMeta,
        clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta),
      );
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('photo_bytes')) {
      context.handle(
        _photoBytesMeta,
        photoBytes.isAcceptableOrUnknown(data['photo_bytes']!, _photoBytesMeta),
      );
    }
    if (data.containsKey('photo_mime')) {
      context.handle(
        _photoMimeMeta,
        photoMime.isAcceptableOrUnknown(data['photo_mime']!, _photoMimeMeta),
      );
    }
    if (data.containsKey('pending')) {
      context.handle(
        _pendingMeta,
        pending.isAcceptableOrUnknown(data['pending']!, _pendingMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, clientId};
  @override
  CachedMessengerMessage map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedMessengerMessage(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_id'],
      )!,
      threadId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}thread_id'],
      )!,
      clientId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}client_id'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      photoBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}photo_bytes'],
      ),
      photoMime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}photo_mime'],
      ),
      pending: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}pending'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $CachedMessengerMessagesTable createAlias(String alias) {
    return $CachedMessengerMessagesTable(attachedDatabase, alias);
  }
}

class CachedMessengerMessage extends DataClass
    implements Insertable<CachedMessengerMessage> {
  final int userId;
  final int threadId;
  final String clientId;
  final String payload;
  final Uint8List? photoBytes;
  final String? photoMime;
  final bool pending;
  final String createdAt;
  const CachedMessengerMessage({
    required this.userId,
    required this.threadId,
    required this.clientId,
    required this.payload,
    this.photoBytes,
    this.photoMime,
    required this.pending,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<int>(userId);
    map['thread_id'] = Variable<int>(threadId);
    map['client_id'] = Variable<String>(clientId);
    map['payload'] = Variable<String>(payload);
    if (!nullToAbsent || photoBytes != null) {
      map['photo_bytes'] = Variable<Uint8List>(photoBytes);
    }
    if (!nullToAbsent || photoMime != null) {
      map['photo_mime'] = Variable<String>(photoMime);
    }
    map['pending'] = Variable<bool>(pending);
    map['created_at'] = Variable<String>(createdAt);
    return map;
  }

  CachedMessengerMessagesCompanion toCompanion(bool nullToAbsent) {
    return CachedMessengerMessagesCompanion(
      userId: Value(userId),
      threadId: Value(threadId),
      clientId: Value(clientId),
      payload: Value(payload),
      photoBytes: photoBytes == null && nullToAbsent
          ? const Value.absent()
          : Value(photoBytes),
      photoMime: photoMime == null && nullToAbsent
          ? const Value.absent()
          : Value(photoMime),
      pending: Value(pending),
      createdAt: Value(createdAt),
    );
  }

  factory CachedMessengerMessage.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedMessengerMessage(
      userId: serializer.fromJson<int>(json['userId']),
      threadId: serializer.fromJson<int>(json['threadId']),
      clientId: serializer.fromJson<String>(json['clientId']),
      payload: serializer.fromJson<String>(json['payload']),
      photoBytes: serializer.fromJson<Uint8List?>(json['photoBytes']),
      photoMime: serializer.fromJson<String?>(json['photoMime']),
      pending: serializer.fromJson<bool>(json['pending']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<int>(userId),
      'threadId': serializer.toJson<int>(threadId),
      'clientId': serializer.toJson<String>(clientId),
      'payload': serializer.toJson<String>(payload),
      'photoBytes': serializer.toJson<Uint8List?>(photoBytes),
      'photoMime': serializer.toJson<String?>(photoMime),
      'pending': serializer.toJson<bool>(pending),
      'createdAt': serializer.toJson<String>(createdAt),
    };
  }

  CachedMessengerMessage copyWith({
    int? userId,
    int? threadId,
    String? clientId,
    String? payload,
    Value<Uint8List?> photoBytes = const Value.absent(),
    Value<String?> photoMime = const Value.absent(),
    bool? pending,
    String? createdAt,
  }) => CachedMessengerMessage(
    userId: userId ?? this.userId,
    threadId: threadId ?? this.threadId,
    clientId: clientId ?? this.clientId,
    payload: payload ?? this.payload,
    photoBytes: photoBytes.present ? photoBytes.value : this.photoBytes,
    photoMime: photoMime.present ? photoMime.value : this.photoMime,
    pending: pending ?? this.pending,
    createdAt: createdAt ?? this.createdAt,
  );
  CachedMessengerMessage copyWithCompanion(
    CachedMessengerMessagesCompanion data,
  ) {
    return CachedMessengerMessage(
      userId: data.userId.present ? data.userId.value : this.userId,
      threadId: data.threadId.present ? data.threadId.value : this.threadId,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      payload: data.payload.present ? data.payload.value : this.payload,
      photoBytes: data.photoBytes.present
          ? data.photoBytes.value
          : this.photoBytes,
      photoMime: data.photoMime.present ? data.photoMime.value : this.photoMime,
      pending: data.pending.present ? data.pending.value : this.pending,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedMessengerMessage(')
          ..write('userId: $userId, ')
          ..write('threadId: $threadId, ')
          ..write('clientId: $clientId, ')
          ..write('payload: $payload, ')
          ..write('photoBytes: $photoBytes, ')
          ..write('photoMime: $photoMime, ')
          ..write('pending: $pending, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    threadId,
    clientId,
    payload,
    $driftBlobEquality.hash(photoBytes),
    photoMime,
    pending,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedMessengerMessage &&
          other.userId == this.userId &&
          other.threadId == this.threadId &&
          other.clientId == this.clientId &&
          other.payload == this.payload &&
          $driftBlobEquality.equals(other.photoBytes, this.photoBytes) &&
          other.photoMime == this.photoMime &&
          other.pending == this.pending &&
          other.createdAt == this.createdAt);
}

class CachedMessengerMessagesCompanion
    extends UpdateCompanion<CachedMessengerMessage> {
  final Value<int> userId;
  final Value<int> threadId;
  final Value<String> clientId;
  final Value<String> payload;
  final Value<Uint8List?> photoBytes;
  final Value<String?> photoMime;
  final Value<bool> pending;
  final Value<String> createdAt;
  final Value<int> rowid;
  const CachedMessengerMessagesCompanion({
    this.userId = const Value.absent(),
    this.threadId = const Value.absent(),
    this.clientId = const Value.absent(),
    this.payload = const Value.absent(),
    this.photoBytes = const Value.absent(),
    this.photoMime = const Value.absent(),
    this.pending = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedMessengerMessagesCompanion.insert({
    required int userId,
    required int threadId,
    required String clientId,
    required String payload,
    this.photoBytes = const Value.absent(),
    this.photoMime = const Value.absent(),
    this.pending = const Value.absent(),
    required String createdAt,
    this.rowid = const Value.absent(),
  }) : userId = Value(userId),
       threadId = Value(threadId),
       clientId = Value(clientId),
       payload = Value(payload),
       createdAt = Value(createdAt);
  static Insertable<CachedMessengerMessage> custom({
    Expression<int>? userId,
    Expression<int>? threadId,
    Expression<String>? clientId,
    Expression<String>? payload,
    Expression<Uint8List>? photoBytes,
    Expression<String>? photoMime,
    Expression<bool>? pending,
    Expression<String>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (threadId != null) 'thread_id': threadId,
      if (clientId != null) 'client_id': clientId,
      if (payload != null) 'payload': payload,
      if (photoBytes != null) 'photo_bytes': photoBytes,
      if (photoMime != null) 'photo_mime': photoMime,
      if (pending != null) 'pending': pending,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedMessengerMessagesCompanion copyWith({
    Value<int>? userId,
    Value<int>? threadId,
    Value<String>? clientId,
    Value<String>? payload,
    Value<Uint8List?>? photoBytes,
    Value<String?>? photoMime,
    Value<bool>? pending,
    Value<String>? createdAt,
    Value<int>? rowid,
  }) {
    return CachedMessengerMessagesCompanion(
      userId: userId ?? this.userId,
      threadId: threadId ?? this.threadId,
      clientId: clientId ?? this.clientId,
      payload: payload ?? this.payload,
      photoBytes: photoBytes ?? this.photoBytes,
      photoMime: photoMime ?? this.photoMime,
      pending: pending ?? this.pending,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<int>(userId.value);
    }
    if (threadId.present) {
      map['thread_id'] = Variable<int>(threadId.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (photoBytes.present) {
      map['photo_bytes'] = Variable<Uint8List>(photoBytes.value);
    }
    if (photoMime.present) {
      map['photo_mime'] = Variable<String>(photoMime.value);
    }
    if (pending.present) {
      map['pending'] = Variable<bool>(pending.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedMessengerMessagesCompanion(')
          ..write('userId: $userId, ')
          ..write('threadId: $threadId, ')
          ..write('clientId: $clientId, ')
          ..write('payload: $payload, ')
          ..write('photoBytes: $photoBytes, ')
          ..write('photoMime: $photoMime, ')
          ..write('pending: $pending, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$OfflineDatabase extends GeneratedDatabase {
  _$OfflineDatabase(QueryExecutor e) : super(e);
  $OfflineDatabaseManager get managers => $OfflineDatabaseManager(this);
  late final $CachedAssignmentListsTable cachedAssignmentLists =
      $CachedAssignmentListsTable(this);
  late final $CachedProjectEnumeratorAssignmentsTable
  cachedProjectEnumeratorAssignments = $CachedProjectEnumeratorAssignmentsTable(
    this,
  );
  late final $CachedUserSessionsTable cachedUserSessions =
      $CachedUserSessionsTable(this);
  late final $CachedQuestionnairesTable cachedQuestionnaires =
      $CachedQuestionnairesTable(this);
  late final $CachedInterviewDraftsTable cachedInterviewDrafts =
      $CachedInterviewDraftsTable(this);
  late final $CachedSubmissionOutboxTable cachedSubmissionOutbox =
      $CachedSubmissionOutboxTable(this);
  late final $CachedSubmittedInterviewsTable cachedSubmittedInterviews =
      $CachedSubmittedInterviewsTable(this);
  late final $CachedSubmittedInterviewMediaTable cachedSubmittedInterviewMedia =
      $CachedSubmittedInterviewMediaTable(this);
  late final $CachedOfflineMediaTable cachedOfflineMedia =
      $CachedOfflineMediaTable(this);
  late final $CachedAudioRecordingChunksTable cachedAudioRecordingChunks =
      $CachedAudioRecordingChunksTable(this);
  late final $CachedLocationHistoryTable cachedLocationHistory =
      $CachedLocationHistoryTable(this);
  late final $CachedIdentityCapturesTable cachedIdentityCaptures =
      $CachedIdentityCapturesTable(this);
  late final $CachedMessengerThreadsTable cachedMessengerThreads =
      $CachedMessengerThreadsTable(this);
  late final $CachedMessengerMessagesTable cachedMessengerMessages =
      $CachedMessengerMessagesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    cachedAssignmentLists,
    cachedProjectEnumeratorAssignments,
    cachedUserSessions,
    cachedQuestionnaires,
    cachedInterviewDrafts,
    cachedSubmissionOutbox,
    cachedSubmittedInterviews,
    cachedSubmittedInterviewMedia,
    cachedOfflineMedia,
    cachedAudioRecordingChunks,
    cachedLocationHistory,
    cachedIdentityCaptures,
    cachedMessengerThreads,
    cachedMessengerMessages,
  ];
}

typedef $$CachedAssignmentListsTableCreateCompanionBuilder =
    CachedAssignmentListsCompanion Function({
      Value<int> userId,
      required String payload,
    });
typedef $$CachedAssignmentListsTableUpdateCompanionBuilder =
    CachedAssignmentListsCompanion Function({
      Value<int> userId,
      Value<String> payload,
    });

class $$CachedAssignmentListsTableFilterComposer
    extends Composer<_$OfflineDatabase, $CachedAssignmentListsTable> {
  $$CachedAssignmentListsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedAssignmentListsTableOrderingComposer
    extends Composer<_$OfflineDatabase, $CachedAssignmentListsTable> {
  $$CachedAssignmentListsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedAssignmentListsTableAnnotationComposer
    extends Composer<_$OfflineDatabase, $CachedAssignmentListsTable> {
  $$CachedAssignmentListsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);
}

class $$CachedAssignmentListsTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $CachedAssignmentListsTable,
          CachedAssignmentList,
          $$CachedAssignmentListsTableFilterComposer,
          $$CachedAssignmentListsTableOrderingComposer,
          $$CachedAssignmentListsTableAnnotationComposer,
          $$CachedAssignmentListsTableCreateCompanionBuilder,
          $$CachedAssignmentListsTableUpdateCompanionBuilder,
          (
            CachedAssignmentList,
            BaseReferences<
              _$OfflineDatabase,
              $CachedAssignmentListsTable,
              CachedAssignmentList
            >,
          ),
          CachedAssignmentList,
          PrefetchHooks Function()
        > {
  $$CachedAssignmentListsTableTableManager(
    _$OfflineDatabase db,
    $CachedAssignmentListsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedAssignmentListsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$CachedAssignmentListsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CachedAssignmentListsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> userId = const Value.absent(),
                Value<String> payload = const Value.absent(),
              }) => CachedAssignmentListsCompanion(
                userId: userId,
                payload: payload,
              ),
          createCompanionCallback:
              ({
                Value<int> userId = const Value.absent(),
                required String payload,
              }) => CachedAssignmentListsCompanion.insert(
                userId: userId,
                payload: payload,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $CachedAssignmentListsTable,
                    CachedAssignmentList
                  >(table),
                  BaseReferences<
                    _$OfflineDatabase,
                    $CachedAssignmentListsTable,
                    CachedAssignmentList
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedAssignmentListsTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $CachedAssignmentListsTable,
      CachedAssignmentList,
      $$CachedAssignmentListsTableFilterComposer,
      $$CachedAssignmentListsTableOrderingComposer,
      $$CachedAssignmentListsTableAnnotationComposer,
      $$CachedAssignmentListsTableCreateCompanionBuilder,
      $$CachedAssignmentListsTableUpdateCompanionBuilder,
      (
        CachedAssignmentList,
        BaseReferences<
          _$OfflineDatabase,
          $CachedAssignmentListsTable,
          CachedAssignmentList
        >,
      ),
      CachedAssignmentList,
      PrefetchHooks Function()
    >;
typedef $$CachedProjectEnumeratorAssignmentsTableCreateCompanionBuilder =
    CachedProjectEnumeratorAssignmentsCompanion Function({
      required int userId,
      required int assignmentId,
      required int projectId,
      required int formId,
      required int enumeratorId,
      required String payload,
      Value<int> rowid,
    });
typedef $$CachedProjectEnumeratorAssignmentsTableUpdateCompanionBuilder =
    CachedProjectEnumeratorAssignmentsCompanion Function({
      Value<int> userId,
      Value<int> assignmentId,
      Value<int> projectId,
      Value<int> formId,
      Value<int> enumeratorId,
      Value<String> payload,
      Value<int> rowid,
    });

class $$CachedProjectEnumeratorAssignmentsTableFilterComposer
    extends
        Composer<_$OfflineDatabase, $CachedProjectEnumeratorAssignmentsTable> {
  $$CachedProjectEnumeratorAssignmentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get projectId => $composableBuilder(
    column: $table.projectId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get formId => $composableBuilder(
    column: $table.formId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get enumeratorId => $composableBuilder(
    column: $table.enumeratorId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedProjectEnumeratorAssignmentsTableOrderingComposer
    extends
        Composer<_$OfflineDatabase, $CachedProjectEnumeratorAssignmentsTable> {
  $$CachedProjectEnumeratorAssignmentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get projectId => $composableBuilder(
    column: $table.projectId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get formId => $composableBuilder(
    column: $table.formId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get enumeratorId => $composableBuilder(
    column: $table.enumeratorId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedProjectEnumeratorAssignmentsTableAnnotationComposer
    extends
        Composer<_$OfflineDatabase, $CachedProjectEnumeratorAssignmentsTable> {
  $$CachedProjectEnumeratorAssignmentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get projectId =>
      $composableBuilder(column: $table.projectId, builder: (column) => column);

  GeneratedColumn<int> get formId =>
      $composableBuilder(column: $table.formId, builder: (column) => column);

  GeneratedColumn<int> get enumeratorId => $composableBuilder(
    column: $table.enumeratorId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);
}

class $$CachedProjectEnumeratorAssignmentsTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $CachedProjectEnumeratorAssignmentsTable,
          CachedProjectEnumeratorAssignment,
          $$CachedProjectEnumeratorAssignmentsTableFilterComposer,
          $$CachedProjectEnumeratorAssignmentsTableOrderingComposer,
          $$CachedProjectEnumeratorAssignmentsTableAnnotationComposer,
          $$CachedProjectEnumeratorAssignmentsTableCreateCompanionBuilder,
          $$CachedProjectEnumeratorAssignmentsTableUpdateCompanionBuilder,
          (
            CachedProjectEnumeratorAssignment,
            BaseReferences<
              _$OfflineDatabase,
              $CachedProjectEnumeratorAssignmentsTable,
              CachedProjectEnumeratorAssignment
            >,
          ),
          CachedProjectEnumeratorAssignment,
          PrefetchHooks Function()
        > {
  $$CachedProjectEnumeratorAssignmentsTableTableManager(
    _$OfflineDatabase db,
    $CachedProjectEnumeratorAssignmentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedProjectEnumeratorAssignmentsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$CachedProjectEnumeratorAssignmentsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CachedProjectEnumeratorAssignmentsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> userId = const Value.absent(),
                Value<int> assignmentId = const Value.absent(),
                Value<int> projectId = const Value.absent(),
                Value<int> formId = const Value.absent(),
                Value<int> enumeratorId = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedProjectEnumeratorAssignmentsCompanion(
                userId: userId,
                assignmentId: assignmentId,
                projectId: projectId,
                formId: formId,
                enumeratorId: enumeratorId,
                payload: payload,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int userId,
                required int assignmentId,
                required int projectId,
                required int formId,
                required int enumeratorId,
                required String payload,
                Value<int> rowid = const Value.absent(),
              }) => CachedProjectEnumeratorAssignmentsCompanion.insert(
                userId: userId,
                assignmentId: assignmentId,
                projectId: projectId,
                formId: formId,
                enumeratorId: enumeratorId,
                payload: payload,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $CachedProjectEnumeratorAssignmentsTable,
                    CachedProjectEnumeratorAssignment
                  >(table),
                  BaseReferences<
                    _$OfflineDatabase,
                    $CachedProjectEnumeratorAssignmentsTable,
                    CachedProjectEnumeratorAssignment
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedProjectEnumeratorAssignmentsTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $CachedProjectEnumeratorAssignmentsTable,
      CachedProjectEnumeratorAssignment,
      $$CachedProjectEnumeratorAssignmentsTableFilterComposer,
      $$CachedProjectEnumeratorAssignmentsTableOrderingComposer,
      $$CachedProjectEnumeratorAssignmentsTableAnnotationComposer,
      $$CachedProjectEnumeratorAssignmentsTableCreateCompanionBuilder,
      $$CachedProjectEnumeratorAssignmentsTableUpdateCompanionBuilder,
      (
        CachedProjectEnumeratorAssignment,
        BaseReferences<
          _$OfflineDatabase,
          $CachedProjectEnumeratorAssignmentsTable,
          CachedProjectEnumeratorAssignment
        >,
      ),
      CachedProjectEnumeratorAssignment,
      PrefetchHooks Function()
    >;
typedef $$CachedUserSessionsTableCreateCompanionBuilder =
    CachedUserSessionsCompanion Function({
      Value<int> userId,
      required String payload,
    });
typedef $$CachedUserSessionsTableUpdateCompanionBuilder =
    CachedUserSessionsCompanion Function({
      Value<int> userId,
      Value<String> payload,
    });

class $$CachedUserSessionsTableFilterComposer
    extends Composer<_$OfflineDatabase, $CachedUserSessionsTable> {
  $$CachedUserSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedUserSessionsTableOrderingComposer
    extends Composer<_$OfflineDatabase, $CachedUserSessionsTable> {
  $$CachedUserSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedUserSessionsTableAnnotationComposer
    extends Composer<_$OfflineDatabase, $CachedUserSessionsTable> {
  $$CachedUserSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);
}

class $$CachedUserSessionsTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $CachedUserSessionsTable,
          CachedUserSession,
          $$CachedUserSessionsTableFilterComposer,
          $$CachedUserSessionsTableOrderingComposer,
          $$CachedUserSessionsTableAnnotationComposer,
          $$CachedUserSessionsTableCreateCompanionBuilder,
          $$CachedUserSessionsTableUpdateCompanionBuilder,
          (
            CachedUserSession,
            BaseReferences<
              _$OfflineDatabase,
              $CachedUserSessionsTable,
              CachedUserSession
            >,
          ),
          CachedUserSession,
          PrefetchHooks Function()
        > {
  $$CachedUserSessionsTableTableManager(
    _$OfflineDatabase db,
    $CachedUserSessionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedUserSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedUserSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedUserSessionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback: ({
            Value<int> userId = const Value.absent(),
            Value<String> payload = const Value.absent(),
          }) => CachedUserSessionsCompanion(userId: userId, payload: payload),
          createCompanionCallback:
              ({
                Value<int> userId = const Value.absent(),
                required String payload,
              }) => CachedUserSessionsCompanion.insert(
                userId: userId,
                payload: payload,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CachedUserSessionsTable, CachedUserSession>(
                    table,
                  ),
                  BaseReferences<
                    _$OfflineDatabase,
                    $CachedUserSessionsTable,
                    CachedUserSession
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedUserSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $CachedUserSessionsTable,
      CachedUserSession,
      $$CachedUserSessionsTableFilterComposer,
      $$CachedUserSessionsTableOrderingComposer,
      $$CachedUserSessionsTableAnnotationComposer,
      $$CachedUserSessionsTableCreateCompanionBuilder,
      $$CachedUserSessionsTableUpdateCompanionBuilder,
      (
        CachedUserSession,
        BaseReferences<
          _$OfflineDatabase,
          $CachedUserSessionsTable,
          CachedUserSession
        >,
      ),
      CachedUserSession,
      PrefetchHooks Function()
    >;
typedef $$CachedQuestionnairesTableCreateCompanionBuilder =
    CachedQuestionnairesCompanion Function({
      required int userId,
      required int assignmentId,
      required int formId,
      required int versionId,
      required String payload,
      Value<int> rowid,
    });
typedef $$CachedQuestionnairesTableUpdateCompanionBuilder =
    CachedQuestionnairesCompanion Function({
      Value<int> userId,
      Value<int> assignmentId,
      Value<int> formId,
      Value<int> versionId,
      Value<String> payload,
      Value<int> rowid,
    });

class $$CachedQuestionnairesTableFilterComposer
    extends Composer<_$OfflineDatabase, $CachedQuestionnairesTable> {
  $$CachedQuestionnairesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get formId => $composableBuilder(
    column: $table.formId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get versionId => $composableBuilder(
    column: $table.versionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedQuestionnairesTableOrderingComposer
    extends Composer<_$OfflineDatabase, $CachedQuestionnairesTable> {
  $$CachedQuestionnairesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get formId => $composableBuilder(
    column: $table.formId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get versionId => $composableBuilder(
    column: $table.versionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedQuestionnairesTableAnnotationComposer
    extends Composer<_$OfflineDatabase, $CachedQuestionnairesTable> {
  $$CachedQuestionnairesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get formId =>
      $composableBuilder(column: $table.formId, builder: (column) => column);

  GeneratedColumn<int> get versionId =>
      $composableBuilder(column: $table.versionId, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);
}

class $$CachedQuestionnairesTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $CachedQuestionnairesTable,
          CachedQuestionnaire,
          $$CachedQuestionnairesTableFilterComposer,
          $$CachedQuestionnairesTableOrderingComposer,
          $$CachedQuestionnairesTableAnnotationComposer,
          $$CachedQuestionnairesTableCreateCompanionBuilder,
          $$CachedQuestionnairesTableUpdateCompanionBuilder,
          (
            CachedQuestionnaire,
            BaseReferences<
              _$OfflineDatabase,
              $CachedQuestionnairesTable,
              CachedQuestionnaire
            >,
          ),
          CachedQuestionnaire,
          PrefetchHooks Function()
        > {
  $$CachedQuestionnairesTableTableManager(
    _$OfflineDatabase db,
    $CachedQuestionnairesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedQuestionnairesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedQuestionnairesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CachedQuestionnairesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> userId = const Value.absent(),
                Value<int> assignmentId = const Value.absent(),
                Value<int> formId = const Value.absent(),
                Value<int> versionId = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedQuestionnairesCompanion(
                userId: userId,
                assignmentId: assignmentId,
                formId: formId,
                versionId: versionId,
                payload: payload,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int userId,
                required int assignmentId,
                required int formId,
                required int versionId,
                required String payload,
                Value<int> rowid = const Value.absent(),
              }) => CachedQuestionnairesCompanion.insert(
                userId: userId,
                assignmentId: assignmentId,
                formId: formId,
                versionId: versionId,
                payload: payload,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CachedQuestionnairesTable, CachedQuestionnaire>(
                    table,
                  ),
                  BaseReferences<
                    _$OfflineDatabase,
                    $CachedQuestionnairesTable,
                    CachedQuestionnaire
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedQuestionnairesTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $CachedQuestionnairesTable,
      CachedQuestionnaire,
      $$CachedQuestionnairesTableFilterComposer,
      $$CachedQuestionnairesTableOrderingComposer,
      $$CachedQuestionnairesTableAnnotationComposer,
      $$CachedQuestionnairesTableCreateCompanionBuilder,
      $$CachedQuestionnairesTableUpdateCompanionBuilder,
      (
        CachedQuestionnaire,
        BaseReferences<
          _$OfflineDatabase,
          $CachedQuestionnairesTable,
          CachedQuestionnaire
        >,
      ),
      CachedQuestionnaire,
      PrefetchHooks Function()
    >;
typedef $$CachedInterviewDraftsTableCreateCompanionBuilder =
    CachedInterviewDraftsCompanion Function({
      required int userId,
      required int assignmentId,
      required int formId,
      required int versionId,
      required String payload,
      Value<int> rowid,
    });
typedef $$CachedInterviewDraftsTableUpdateCompanionBuilder =
    CachedInterviewDraftsCompanion Function({
      Value<int> userId,
      Value<int> assignmentId,
      Value<int> formId,
      Value<int> versionId,
      Value<String> payload,
      Value<int> rowid,
    });

class $$CachedInterviewDraftsTableFilterComposer
    extends Composer<_$OfflineDatabase, $CachedInterviewDraftsTable> {
  $$CachedInterviewDraftsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get formId => $composableBuilder(
    column: $table.formId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get versionId => $composableBuilder(
    column: $table.versionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedInterviewDraftsTableOrderingComposer
    extends Composer<_$OfflineDatabase, $CachedInterviewDraftsTable> {
  $$CachedInterviewDraftsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get formId => $composableBuilder(
    column: $table.formId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get versionId => $composableBuilder(
    column: $table.versionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedInterviewDraftsTableAnnotationComposer
    extends Composer<_$OfflineDatabase, $CachedInterviewDraftsTable> {
  $$CachedInterviewDraftsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get formId =>
      $composableBuilder(column: $table.formId, builder: (column) => column);

  GeneratedColumn<int> get versionId =>
      $composableBuilder(column: $table.versionId, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);
}

class $$CachedInterviewDraftsTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $CachedInterviewDraftsTable,
          CachedInterviewDraft,
          $$CachedInterviewDraftsTableFilterComposer,
          $$CachedInterviewDraftsTableOrderingComposer,
          $$CachedInterviewDraftsTableAnnotationComposer,
          $$CachedInterviewDraftsTableCreateCompanionBuilder,
          $$CachedInterviewDraftsTableUpdateCompanionBuilder,
          (
            CachedInterviewDraft,
            BaseReferences<
              _$OfflineDatabase,
              $CachedInterviewDraftsTable,
              CachedInterviewDraft
            >,
          ),
          CachedInterviewDraft,
          PrefetchHooks Function()
        > {
  $$CachedInterviewDraftsTableTableManager(
    _$OfflineDatabase db,
    $CachedInterviewDraftsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedInterviewDraftsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$CachedInterviewDraftsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CachedInterviewDraftsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> userId = const Value.absent(),
                Value<int> assignmentId = const Value.absent(),
                Value<int> formId = const Value.absent(),
                Value<int> versionId = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedInterviewDraftsCompanion(
                userId: userId,
                assignmentId: assignmentId,
                formId: formId,
                versionId: versionId,
                payload: payload,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int userId,
                required int assignmentId,
                required int formId,
                required int versionId,
                required String payload,
                Value<int> rowid = const Value.absent(),
              }) => CachedInterviewDraftsCompanion.insert(
                userId: userId,
                assignmentId: assignmentId,
                formId: formId,
                versionId: versionId,
                payload: payload,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $CachedInterviewDraftsTable,
                    CachedInterviewDraft
                  >(table),
                  BaseReferences<
                    _$OfflineDatabase,
                    $CachedInterviewDraftsTable,
                    CachedInterviewDraft
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedInterviewDraftsTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $CachedInterviewDraftsTable,
      CachedInterviewDraft,
      $$CachedInterviewDraftsTableFilterComposer,
      $$CachedInterviewDraftsTableOrderingComposer,
      $$CachedInterviewDraftsTableAnnotationComposer,
      $$CachedInterviewDraftsTableCreateCompanionBuilder,
      $$CachedInterviewDraftsTableUpdateCompanionBuilder,
      (
        CachedInterviewDraft,
        BaseReferences<
          _$OfflineDatabase,
          $CachedInterviewDraftsTable,
          CachedInterviewDraft
        >,
      ),
      CachedInterviewDraft,
      PrefetchHooks Function()
    >;
typedef $$CachedSubmissionOutboxTableCreateCompanionBuilder =
    CachedSubmissionOutboxCompanion Function({
      required int userId,
      required String instanceId,
      required int assignmentId,
      required int formId,
      required int versionId,
      required String payload,
      required String status,
      Value<int> attemptCount,
      Value<String?> lastError,
      required String createdAt,
      Value<int> rowid,
    });
typedef $$CachedSubmissionOutboxTableUpdateCompanionBuilder =
    CachedSubmissionOutboxCompanion Function({
      Value<int> userId,
      Value<String> instanceId,
      Value<int> assignmentId,
      Value<int> formId,
      Value<int> versionId,
      Value<String> payload,
      Value<String> status,
      Value<int> attemptCount,
      Value<String?> lastError,
      Value<String> createdAt,
      Value<int> rowid,
    });

class $$CachedSubmissionOutboxTableFilterComposer
    extends Composer<_$OfflineDatabase, $CachedSubmissionOutboxTable> {
  $$CachedSubmissionOutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get instanceId => $composableBuilder(
    column: $table.instanceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get formId => $composableBuilder(
    column: $table.formId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get versionId => $composableBuilder(
    column: $table.versionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedSubmissionOutboxTableOrderingComposer
    extends Composer<_$OfflineDatabase, $CachedSubmissionOutboxTable> {
  $$CachedSubmissionOutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get instanceId => $composableBuilder(
    column: $table.instanceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get formId => $composableBuilder(
    column: $table.formId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get versionId => $composableBuilder(
    column: $table.versionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedSubmissionOutboxTableAnnotationComposer
    extends Composer<_$OfflineDatabase, $CachedSubmissionOutboxTable> {
  $$CachedSubmissionOutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get instanceId => $composableBuilder(
    column: $table.instanceId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get formId =>
      $composableBuilder(column: $table.formId, builder: (column) => column);

  GeneratedColumn<int> get versionId =>
      $composableBuilder(column: $table.versionId, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$CachedSubmissionOutboxTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $CachedSubmissionOutboxTable,
          CachedSubmissionOutboxData,
          $$CachedSubmissionOutboxTableFilterComposer,
          $$CachedSubmissionOutboxTableOrderingComposer,
          $$CachedSubmissionOutboxTableAnnotationComposer,
          $$CachedSubmissionOutboxTableCreateCompanionBuilder,
          $$CachedSubmissionOutboxTableUpdateCompanionBuilder,
          (
            CachedSubmissionOutboxData,
            BaseReferences<
              _$OfflineDatabase,
              $CachedSubmissionOutboxTable,
              CachedSubmissionOutboxData
            >,
          ),
          CachedSubmissionOutboxData,
          PrefetchHooks Function()
        > {
  $$CachedSubmissionOutboxTableTableManager(
    _$OfflineDatabase db,
    $CachedSubmissionOutboxTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedSubmissionOutboxTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$CachedSubmissionOutboxTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CachedSubmissionOutboxTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> userId = const Value.absent(),
                Value<String> instanceId = const Value.absent(),
                Value<int> assignmentId = const Value.absent(),
                Value<int> formId = const Value.absent(),
                Value<int> versionId = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> attemptCount = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedSubmissionOutboxCompanion(
                userId: userId,
                instanceId: instanceId,
                assignmentId: assignmentId,
                formId: formId,
                versionId: versionId,
                payload: payload,
                status: status,
                attemptCount: attemptCount,
                lastError: lastError,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int userId,
                required String instanceId,
                required int assignmentId,
                required int formId,
                required int versionId,
                required String payload,
                required String status,
                Value<int> attemptCount = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                required String createdAt,
                Value<int> rowid = const Value.absent(),
              }) => CachedSubmissionOutboxCompanion.insert(
                userId: userId,
                instanceId: instanceId,
                assignmentId: assignmentId,
                formId: formId,
                versionId: versionId,
                payload: payload,
                status: status,
                attemptCount: attemptCount,
                lastError: lastError,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $CachedSubmissionOutboxTable,
                    CachedSubmissionOutboxData
                  >(table),
                  BaseReferences<
                    _$OfflineDatabase,
                    $CachedSubmissionOutboxTable,
                    CachedSubmissionOutboxData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedSubmissionOutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $CachedSubmissionOutboxTable,
      CachedSubmissionOutboxData,
      $$CachedSubmissionOutboxTableFilterComposer,
      $$CachedSubmissionOutboxTableOrderingComposer,
      $$CachedSubmissionOutboxTableAnnotationComposer,
      $$CachedSubmissionOutboxTableCreateCompanionBuilder,
      $$CachedSubmissionOutboxTableUpdateCompanionBuilder,
      (
        CachedSubmissionOutboxData,
        BaseReferences<
          _$OfflineDatabase,
          $CachedSubmissionOutboxTable,
          CachedSubmissionOutboxData
        >,
      ),
      CachedSubmissionOutboxData,
      PrefetchHooks Function()
    >;
typedef $$CachedSubmittedInterviewsTableCreateCompanionBuilder =
    CachedSubmittedInterviewsCompanion Function({
      required int userId,
      required String instanceId,
      required int serverSubmissionId,
      required int assignmentId,
      required int formId,
      required int versionId,
      required String answers,
      required String acknowledgedAt,
      Value<int> rowid,
    });
typedef $$CachedSubmittedInterviewsTableUpdateCompanionBuilder =
    CachedSubmittedInterviewsCompanion Function({
      Value<int> userId,
      Value<String> instanceId,
      Value<int> serverSubmissionId,
      Value<int> assignmentId,
      Value<int> formId,
      Value<int> versionId,
      Value<String> answers,
      Value<String> acknowledgedAt,
      Value<int> rowid,
    });

class $$CachedSubmittedInterviewsTableFilterComposer
    extends Composer<_$OfflineDatabase, $CachedSubmittedInterviewsTable> {
  $$CachedSubmittedInterviewsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get instanceId => $composableBuilder(
    column: $table.instanceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverSubmissionId => $composableBuilder(
    column: $table.serverSubmissionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get formId => $composableBuilder(
    column: $table.formId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get versionId => $composableBuilder(
    column: $table.versionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get answers => $composableBuilder(
    column: $table.answers,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get acknowledgedAt => $composableBuilder(
    column: $table.acknowledgedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedSubmittedInterviewsTableOrderingComposer
    extends Composer<_$OfflineDatabase, $CachedSubmittedInterviewsTable> {
  $$CachedSubmittedInterviewsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get instanceId => $composableBuilder(
    column: $table.instanceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverSubmissionId => $composableBuilder(
    column: $table.serverSubmissionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get formId => $composableBuilder(
    column: $table.formId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get versionId => $composableBuilder(
    column: $table.versionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get answers => $composableBuilder(
    column: $table.answers,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get acknowledgedAt => $composableBuilder(
    column: $table.acknowledgedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedSubmittedInterviewsTableAnnotationComposer
    extends Composer<_$OfflineDatabase, $CachedSubmittedInterviewsTable> {
  $$CachedSubmittedInterviewsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get instanceId => $composableBuilder(
    column: $table.instanceId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get serverSubmissionId => $composableBuilder(
    column: $table.serverSubmissionId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get formId =>
      $composableBuilder(column: $table.formId, builder: (column) => column);

  GeneratedColumn<int> get versionId =>
      $composableBuilder(column: $table.versionId, builder: (column) => column);

  GeneratedColumn<String> get answers =>
      $composableBuilder(column: $table.answers, builder: (column) => column);

  GeneratedColumn<String> get acknowledgedAt => $composableBuilder(
    column: $table.acknowledgedAt,
    builder: (column) => column,
  );
}

class $$CachedSubmittedInterviewsTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $CachedSubmittedInterviewsTable,
          CachedSubmittedInterview,
          $$CachedSubmittedInterviewsTableFilterComposer,
          $$CachedSubmittedInterviewsTableOrderingComposer,
          $$CachedSubmittedInterviewsTableAnnotationComposer,
          $$CachedSubmittedInterviewsTableCreateCompanionBuilder,
          $$CachedSubmittedInterviewsTableUpdateCompanionBuilder,
          (
            CachedSubmittedInterview,
            BaseReferences<
              _$OfflineDatabase,
              $CachedSubmittedInterviewsTable,
              CachedSubmittedInterview
            >,
          ),
          CachedSubmittedInterview,
          PrefetchHooks Function()
        > {
  $$CachedSubmittedInterviewsTableTableManager(
    _$OfflineDatabase db,
    $CachedSubmittedInterviewsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedSubmittedInterviewsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$CachedSubmittedInterviewsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CachedSubmittedInterviewsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> userId = const Value.absent(),
                Value<String> instanceId = const Value.absent(),
                Value<int> serverSubmissionId = const Value.absent(),
                Value<int> assignmentId = const Value.absent(),
                Value<int> formId = const Value.absent(),
                Value<int> versionId = const Value.absent(),
                Value<String> answers = const Value.absent(),
                Value<String> acknowledgedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedSubmittedInterviewsCompanion(
                userId: userId,
                instanceId: instanceId,
                serverSubmissionId: serverSubmissionId,
                assignmentId: assignmentId,
                formId: formId,
                versionId: versionId,
                answers: answers,
                acknowledgedAt: acknowledgedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int userId,
                required String instanceId,
                required int serverSubmissionId,
                required int assignmentId,
                required int formId,
                required int versionId,
                required String answers,
                required String acknowledgedAt,
                Value<int> rowid = const Value.absent(),
              }) => CachedSubmittedInterviewsCompanion.insert(
                userId: userId,
                instanceId: instanceId,
                serverSubmissionId: serverSubmissionId,
                assignmentId: assignmentId,
                formId: formId,
                versionId: versionId,
                answers: answers,
                acknowledgedAt: acknowledgedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $CachedSubmittedInterviewsTable,
                    CachedSubmittedInterview
                  >(table),
                  BaseReferences<
                    _$OfflineDatabase,
                    $CachedSubmittedInterviewsTable,
                    CachedSubmittedInterview
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedSubmittedInterviewsTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $CachedSubmittedInterviewsTable,
      CachedSubmittedInterview,
      $$CachedSubmittedInterviewsTableFilterComposer,
      $$CachedSubmittedInterviewsTableOrderingComposer,
      $$CachedSubmittedInterviewsTableAnnotationComposer,
      $$CachedSubmittedInterviewsTableCreateCompanionBuilder,
      $$CachedSubmittedInterviewsTableUpdateCompanionBuilder,
      (
        CachedSubmittedInterview,
        BaseReferences<
          _$OfflineDatabase,
          $CachedSubmittedInterviewsTable,
          CachedSubmittedInterview
        >,
      ),
      CachedSubmittedInterview,
      PrefetchHooks Function()
    >;
typedef $$CachedSubmittedInterviewMediaTableCreateCompanionBuilder =
    CachedSubmittedInterviewMediaCompanion Function({
      required int userId,
      required String instanceId,
      required String mediaKey,
      required String questionName,
      required String fileName,
      required String contentType,
      required Uint8List bytes,
      required String sha256,
      required String createdAt,
      Value<int> rowid,
    });
typedef $$CachedSubmittedInterviewMediaTableUpdateCompanionBuilder =
    CachedSubmittedInterviewMediaCompanion Function({
      Value<int> userId,
      Value<String> instanceId,
      Value<String> mediaKey,
      Value<String> questionName,
      Value<String> fileName,
      Value<String> contentType,
      Value<Uint8List> bytes,
      Value<String> sha256,
      Value<String> createdAt,
      Value<int> rowid,
    });

class $$CachedSubmittedInterviewMediaTableFilterComposer
    extends Composer<_$OfflineDatabase, $CachedSubmittedInterviewMediaTable> {
  $$CachedSubmittedInterviewMediaTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get instanceId => $composableBuilder(
    column: $table.instanceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mediaKey => $composableBuilder(
    column: $table.mediaKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get questionName => $composableBuilder(
    column: $table.questionName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedSubmittedInterviewMediaTableOrderingComposer
    extends Composer<_$OfflineDatabase, $CachedSubmittedInterviewMediaTable> {
  $$CachedSubmittedInterviewMediaTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get instanceId => $composableBuilder(
    column: $table.instanceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mediaKey => $composableBuilder(
    column: $table.mediaKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get questionName => $composableBuilder(
    column: $table.questionName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedSubmittedInterviewMediaTableAnnotationComposer
    extends Composer<_$OfflineDatabase, $CachedSubmittedInterviewMediaTable> {
  $$CachedSubmittedInterviewMediaTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get instanceId => $composableBuilder(
    column: $table.instanceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get mediaKey =>
      $composableBuilder(column: $table.mediaKey, builder: (column) => column);

  GeneratedColumn<String> get questionName => $composableBuilder(
    column: $table.questionName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => column);

  GeneratedColumn<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get bytes =>
      $composableBuilder(column: $table.bytes, builder: (column) => column);

  GeneratedColumn<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$CachedSubmittedInterviewMediaTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $CachedSubmittedInterviewMediaTable,
          CachedSubmittedInterviewMediaData,
          $$CachedSubmittedInterviewMediaTableFilterComposer,
          $$CachedSubmittedInterviewMediaTableOrderingComposer,
          $$CachedSubmittedInterviewMediaTableAnnotationComposer,
          $$CachedSubmittedInterviewMediaTableCreateCompanionBuilder,
          $$CachedSubmittedInterviewMediaTableUpdateCompanionBuilder,
          (
            CachedSubmittedInterviewMediaData,
            BaseReferences<
              _$OfflineDatabase,
              $CachedSubmittedInterviewMediaTable,
              CachedSubmittedInterviewMediaData
            >,
          ),
          CachedSubmittedInterviewMediaData,
          PrefetchHooks Function()
        > {
  $$CachedSubmittedInterviewMediaTableTableManager(
    _$OfflineDatabase db,
    $CachedSubmittedInterviewMediaTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedSubmittedInterviewMediaTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$CachedSubmittedInterviewMediaTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CachedSubmittedInterviewMediaTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> userId = const Value.absent(),
                Value<String> instanceId = const Value.absent(),
                Value<String> mediaKey = const Value.absent(),
                Value<String> questionName = const Value.absent(),
                Value<String> fileName = const Value.absent(),
                Value<String> contentType = const Value.absent(),
                Value<Uint8List> bytes = const Value.absent(),
                Value<String> sha256 = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedSubmittedInterviewMediaCompanion(
                userId: userId,
                instanceId: instanceId,
                mediaKey: mediaKey,
                questionName: questionName,
                fileName: fileName,
                contentType: contentType,
                bytes: bytes,
                sha256: sha256,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int userId,
                required String instanceId,
                required String mediaKey,
                required String questionName,
                required String fileName,
                required String contentType,
                required Uint8List bytes,
                required String sha256,
                required String createdAt,
                Value<int> rowid = const Value.absent(),
              }) => CachedSubmittedInterviewMediaCompanion.insert(
                userId: userId,
                instanceId: instanceId,
                mediaKey: mediaKey,
                questionName: questionName,
                fileName: fileName,
                contentType: contentType,
                bytes: bytes,
                sha256: sha256,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $CachedSubmittedInterviewMediaTable,
                    CachedSubmittedInterviewMediaData
                  >(table),
                  BaseReferences<
                    _$OfflineDatabase,
                    $CachedSubmittedInterviewMediaTable,
                    CachedSubmittedInterviewMediaData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedSubmittedInterviewMediaTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $CachedSubmittedInterviewMediaTable,
      CachedSubmittedInterviewMediaData,
      $$CachedSubmittedInterviewMediaTableFilterComposer,
      $$CachedSubmittedInterviewMediaTableOrderingComposer,
      $$CachedSubmittedInterviewMediaTableAnnotationComposer,
      $$CachedSubmittedInterviewMediaTableCreateCompanionBuilder,
      $$CachedSubmittedInterviewMediaTableUpdateCompanionBuilder,
      (
        CachedSubmittedInterviewMediaData,
        BaseReferences<
          _$OfflineDatabase,
          $CachedSubmittedInterviewMediaTable,
          CachedSubmittedInterviewMediaData
        >,
      ),
      CachedSubmittedInterviewMediaData,
      PrefetchHooks Function()
    >;
typedef $$CachedOfflineMediaTableCreateCompanionBuilder =
    CachedOfflineMediaCompanion Function({
      required int userId,
      required String instanceId,
      required String mediaKey,
      required String questionName,
      required String fileName,
      required String contentType,
      required Uint8List bytes,
      required String sha256,
      Value<int?> serverMediaId,
      Value<int> attemptCount,
      Value<String?> lastError,
      required String createdAt,
      Value<int> rowid,
    });
typedef $$CachedOfflineMediaTableUpdateCompanionBuilder =
    CachedOfflineMediaCompanion Function({
      Value<int> userId,
      Value<String> instanceId,
      Value<String> mediaKey,
      Value<String> questionName,
      Value<String> fileName,
      Value<String> contentType,
      Value<Uint8List> bytes,
      Value<String> sha256,
      Value<int?> serverMediaId,
      Value<int> attemptCount,
      Value<String?> lastError,
      Value<String> createdAt,
      Value<int> rowid,
    });

class $$CachedOfflineMediaTableFilterComposer
    extends Composer<_$OfflineDatabase, $CachedOfflineMediaTable> {
  $$CachedOfflineMediaTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get instanceId => $composableBuilder(
    column: $table.instanceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mediaKey => $composableBuilder(
    column: $table.mediaKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get questionName => $composableBuilder(
    column: $table.questionName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverMediaId => $composableBuilder(
    column: $table.serverMediaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedOfflineMediaTableOrderingComposer
    extends Composer<_$OfflineDatabase, $CachedOfflineMediaTable> {
  $$CachedOfflineMediaTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get instanceId => $composableBuilder(
    column: $table.instanceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mediaKey => $composableBuilder(
    column: $table.mediaKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get questionName => $composableBuilder(
    column: $table.questionName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverMediaId => $composableBuilder(
    column: $table.serverMediaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedOfflineMediaTableAnnotationComposer
    extends Composer<_$OfflineDatabase, $CachedOfflineMediaTable> {
  $$CachedOfflineMediaTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get instanceId => $composableBuilder(
    column: $table.instanceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get mediaKey =>
      $composableBuilder(column: $table.mediaKey, builder: (column) => column);

  GeneratedColumn<String> get questionName => $composableBuilder(
    column: $table.questionName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => column);

  GeneratedColumn<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get bytes =>
      $composableBuilder(column: $table.bytes, builder: (column) => column);

  GeneratedColumn<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<int> get serverMediaId => $composableBuilder(
    column: $table.serverMediaId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$CachedOfflineMediaTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $CachedOfflineMediaTable,
          CachedOfflineMediaData,
          $$CachedOfflineMediaTableFilterComposer,
          $$CachedOfflineMediaTableOrderingComposer,
          $$CachedOfflineMediaTableAnnotationComposer,
          $$CachedOfflineMediaTableCreateCompanionBuilder,
          $$CachedOfflineMediaTableUpdateCompanionBuilder,
          (
            CachedOfflineMediaData,
            BaseReferences<
              _$OfflineDatabase,
              $CachedOfflineMediaTable,
              CachedOfflineMediaData
            >,
          ),
          CachedOfflineMediaData,
          PrefetchHooks Function()
        > {
  $$CachedOfflineMediaTableTableManager(
    _$OfflineDatabase db,
    $CachedOfflineMediaTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedOfflineMediaTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedOfflineMediaTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedOfflineMediaTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> userId = const Value.absent(),
                Value<String> instanceId = const Value.absent(),
                Value<String> mediaKey = const Value.absent(),
                Value<String> questionName = const Value.absent(),
                Value<String> fileName = const Value.absent(),
                Value<String> contentType = const Value.absent(),
                Value<Uint8List> bytes = const Value.absent(),
                Value<String> sha256 = const Value.absent(),
                Value<int?> serverMediaId = const Value.absent(),
                Value<int> attemptCount = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedOfflineMediaCompanion(
                userId: userId,
                instanceId: instanceId,
                mediaKey: mediaKey,
                questionName: questionName,
                fileName: fileName,
                contentType: contentType,
                bytes: bytes,
                sha256: sha256,
                serverMediaId: serverMediaId,
                attemptCount: attemptCount,
                lastError: lastError,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int userId,
                required String instanceId,
                required String mediaKey,
                required String questionName,
                required String fileName,
                required String contentType,
                required Uint8List bytes,
                required String sha256,
                Value<int?> serverMediaId = const Value.absent(),
                Value<int> attemptCount = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                required String createdAt,
                Value<int> rowid = const Value.absent(),
              }) => CachedOfflineMediaCompanion.insert(
                userId: userId,
                instanceId: instanceId,
                mediaKey: mediaKey,
                questionName: questionName,
                fileName: fileName,
                contentType: contentType,
                bytes: bytes,
                sha256: sha256,
                serverMediaId: serverMediaId,
                attemptCount: attemptCount,
                lastError: lastError,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CachedOfflineMediaTable, CachedOfflineMediaData>(
                    table,
                  ),
                  BaseReferences<
                    _$OfflineDatabase,
                    $CachedOfflineMediaTable,
                    CachedOfflineMediaData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedOfflineMediaTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $CachedOfflineMediaTable,
      CachedOfflineMediaData,
      $$CachedOfflineMediaTableFilterComposer,
      $$CachedOfflineMediaTableOrderingComposer,
      $$CachedOfflineMediaTableAnnotationComposer,
      $$CachedOfflineMediaTableCreateCompanionBuilder,
      $$CachedOfflineMediaTableUpdateCompanionBuilder,
      (
        CachedOfflineMediaData,
        BaseReferences<
          _$OfflineDatabase,
          $CachedOfflineMediaTable,
          CachedOfflineMediaData
        >,
      ),
      CachedOfflineMediaData,
      PrefetchHooks Function()
    >;
typedef $$CachedAudioRecordingChunksTableCreateCompanionBuilder =
    CachedAudioRecordingChunksCompanion Function({
      required int userId,
      required String instanceId,
      required String questionName,
      required int chunkIndex,
      required Uint8List bytes,
      required String updatedAt,
      Value<int> rowid,
    });
typedef $$CachedAudioRecordingChunksTableUpdateCompanionBuilder =
    CachedAudioRecordingChunksCompanion Function({
      Value<int> userId,
      Value<String> instanceId,
      Value<String> questionName,
      Value<int> chunkIndex,
      Value<Uint8List> bytes,
      Value<String> updatedAt,
      Value<int> rowid,
    });

class $$CachedAudioRecordingChunksTableFilterComposer
    extends Composer<_$OfflineDatabase, $CachedAudioRecordingChunksTable> {
  $$CachedAudioRecordingChunksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get instanceId => $composableBuilder(
    column: $table.instanceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get questionName => $composableBuilder(
    column: $table.questionName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get chunkIndex => $composableBuilder(
    column: $table.chunkIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedAudioRecordingChunksTableOrderingComposer
    extends Composer<_$OfflineDatabase, $CachedAudioRecordingChunksTable> {
  $$CachedAudioRecordingChunksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get instanceId => $composableBuilder(
    column: $table.instanceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get questionName => $composableBuilder(
    column: $table.questionName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get chunkIndex => $composableBuilder(
    column: $table.chunkIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedAudioRecordingChunksTableAnnotationComposer
    extends Composer<_$OfflineDatabase, $CachedAudioRecordingChunksTable> {
  $$CachedAudioRecordingChunksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get instanceId => $composableBuilder(
    column: $table.instanceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get questionName => $composableBuilder(
    column: $table.questionName,
    builder: (column) => column,
  );

  GeneratedColumn<int> get chunkIndex => $composableBuilder(
    column: $table.chunkIndex,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get bytes =>
      $composableBuilder(column: $table.bytes, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$CachedAudioRecordingChunksTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $CachedAudioRecordingChunksTable,
          CachedAudioRecordingChunk,
          $$CachedAudioRecordingChunksTableFilterComposer,
          $$CachedAudioRecordingChunksTableOrderingComposer,
          $$CachedAudioRecordingChunksTableAnnotationComposer,
          $$CachedAudioRecordingChunksTableCreateCompanionBuilder,
          $$CachedAudioRecordingChunksTableUpdateCompanionBuilder,
          (
            CachedAudioRecordingChunk,
            BaseReferences<
              _$OfflineDatabase,
              $CachedAudioRecordingChunksTable,
              CachedAudioRecordingChunk
            >,
          ),
          CachedAudioRecordingChunk,
          PrefetchHooks Function()
        > {
  $$CachedAudioRecordingChunksTableTableManager(
    _$OfflineDatabase db,
    $CachedAudioRecordingChunksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedAudioRecordingChunksTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$CachedAudioRecordingChunksTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CachedAudioRecordingChunksTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> userId = const Value.absent(),
                Value<String> instanceId = const Value.absent(),
                Value<String> questionName = const Value.absent(),
                Value<int> chunkIndex = const Value.absent(),
                Value<Uint8List> bytes = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedAudioRecordingChunksCompanion(
                userId: userId,
                instanceId: instanceId,
                questionName: questionName,
                chunkIndex: chunkIndex,
                bytes: bytes,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int userId,
                required String instanceId,
                required String questionName,
                required int chunkIndex,
                required Uint8List bytes,
                required String updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => CachedAudioRecordingChunksCompanion.insert(
                userId: userId,
                instanceId: instanceId,
                questionName: questionName,
                chunkIndex: chunkIndex,
                bytes: bytes,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $CachedAudioRecordingChunksTable,
                    CachedAudioRecordingChunk
                  >(table),
                  BaseReferences<
                    _$OfflineDatabase,
                    $CachedAudioRecordingChunksTable,
                    CachedAudioRecordingChunk
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedAudioRecordingChunksTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $CachedAudioRecordingChunksTable,
      CachedAudioRecordingChunk,
      $$CachedAudioRecordingChunksTableFilterComposer,
      $$CachedAudioRecordingChunksTableOrderingComposer,
      $$CachedAudioRecordingChunksTableAnnotationComposer,
      $$CachedAudioRecordingChunksTableCreateCompanionBuilder,
      $$CachedAudioRecordingChunksTableUpdateCompanionBuilder,
      (
        CachedAudioRecordingChunk,
        BaseReferences<
          _$OfflineDatabase,
          $CachedAudioRecordingChunksTable,
          CachedAudioRecordingChunk
        >,
      ),
      CachedAudioRecordingChunk,
      PrefetchHooks Function()
    >;
typedef $$CachedLocationHistoryTableCreateCompanionBuilder =
    CachedLocationHistoryCompanion Function({
      required int userId,
      required String clientId,
      required double latitude,
      required double longitude,
      Value<double?> accuracy,
      Value<int?> battery,
      required String capturedAt,
      Value<int?> assignmentId,
      Value<int> attemptCount,
      Value<String?> lastError,
      required String queuedAt,
      Value<int> rowid,
    });
typedef $$CachedLocationHistoryTableUpdateCompanionBuilder =
    CachedLocationHistoryCompanion Function({
      Value<int> userId,
      Value<String> clientId,
      Value<double> latitude,
      Value<double> longitude,
      Value<double?> accuracy,
      Value<int?> battery,
      Value<String> capturedAt,
      Value<int?> assignmentId,
      Value<int> attemptCount,
      Value<String?> lastError,
      Value<String> queuedAt,
      Value<int> rowid,
    });

class $$CachedLocationHistoryTableFilterComposer
    extends Composer<_$OfflineDatabase, $CachedLocationHistoryTable> {
  $$CachedLocationHistoryTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get clientId => $composableBuilder(
    column: $table.clientId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get accuracy => $composableBuilder(
    column: $table.accuracy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get battery => $composableBuilder(
    column: $table.battery,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get queuedAt => $composableBuilder(
    column: $table.queuedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedLocationHistoryTableOrderingComposer
    extends Composer<_$OfflineDatabase, $CachedLocationHistoryTable> {
  $$CachedLocationHistoryTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get clientId => $composableBuilder(
    column: $table.clientId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get accuracy => $composableBuilder(
    column: $table.accuracy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get battery => $composableBuilder(
    column: $table.battery,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get queuedAt => $composableBuilder(
    column: $table.queuedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedLocationHistoryTableAnnotationComposer
    extends Composer<_$OfflineDatabase, $CachedLocationHistoryTable> {
  $$CachedLocationHistoryTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => column);

  GeneratedColumn<double> get latitude =>
      $composableBuilder(column: $table.latitude, builder: (column) => column);

  GeneratedColumn<double> get longitude =>
      $composableBuilder(column: $table.longitude, builder: (column) => column);

  GeneratedColumn<double> get accuracy =>
      $composableBuilder(column: $table.accuracy, builder: (column) => column);

  GeneratedColumn<int> get battery =>
      $composableBuilder(column: $table.battery, builder: (column) => column);

  GeneratedColumn<String> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<String> get queuedAt =>
      $composableBuilder(column: $table.queuedAt, builder: (column) => column);
}

class $$CachedLocationHistoryTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $CachedLocationHistoryTable,
          CachedLocationHistoryData,
          $$CachedLocationHistoryTableFilterComposer,
          $$CachedLocationHistoryTableOrderingComposer,
          $$CachedLocationHistoryTableAnnotationComposer,
          $$CachedLocationHistoryTableCreateCompanionBuilder,
          $$CachedLocationHistoryTableUpdateCompanionBuilder,
          (
            CachedLocationHistoryData,
            BaseReferences<
              _$OfflineDatabase,
              $CachedLocationHistoryTable,
              CachedLocationHistoryData
            >,
          ),
          CachedLocationHistoryData,
          PrefetchHooks Function()
        > {
  $$CachedLocationHistoryTableTableManager(
    _$OfflineDatabase db,
    $CachedLocationHistoryTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedLocationHistoryTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$CachedLocationHistoryTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CachedLocationHistoryTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> userId = const Value.absent(),
                Value<String> clientId = const Value.absent(),
                Value<double> latitude = const Value.absent(),
                Value<double> longitude = const Value.absent(),
                Value<double?> accuracy = const Value.absent(),
                Value<int?> battery = const Value.absent(),
                Value<String> capturedAt = const Value.absent(),
                Value<int?> assignmentId = const Value.absent(),
                Value<int> attemptCount = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<String> queuedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedLocationHistoryCompanion(
                userId: userId,
                clientId: clientId,
                latitude: latitude,
                longitude: longitude,
                accuracy: accuracy,
                battery: battery,
                capturedAt: capturedAt,
                assignmentId: assignmentId,
                attemptCount: attemptCount,
                lastError: lastError,
                queuedAt: queuedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int userId,
                required String clientId,
                required double latitude,
                required double longitude,
                Value<double?> accuracy = const Value.absent(),
                Value<int?> battery = const Value.absent(),
                required String capturedAt,
                Value<int?> assignmentId = const Value.absent(),
                Value<int> attemptCount = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                required String queuedAt,
                Value<int> rowid = const Value.absent(),
              }) => CachedLocationHistoryCompanion.insert(
                userId: userId,
                clientId: clientId,
                latitude: latitude,
                longitude: longitude,
                accuracy: accuracy,
                battery: battery,
                capturedAt: capturedAt,
                assignmentId: assignmentId,
                attemptCount: attemptCount,
                lastError: lastError,
                queuedAt: queuedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $CachedLocationHistoryTable,
                    CachedLocationHistoryData
                  >(table),
                  BaseReferences<
                    _$OfflineDatabase,
                    $CachedLocationHistoryTable,
                    CachedLocationHistoryData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedLocationHistoryTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $CachedLocationHistoryTable,
      CachedLocationHistoryData,
      $$CachedLocationHistoryTableFilterComposer,
      $$CachedLocationHistoryTableOrderingComposer,
      $$CachedLocationHistoryTableAnnotationComposer,
      $$CachedLocationHistoryTableCreateCompanionBuilder,
      $$CachedLocationHistoryTableUpdateCompanionBuilder,
      (
        CachedLocationHistoryData,
        BaseReferences<
          _$OfflineDatabase,
          $CachedLocationHistoryTable,
          CachedLocationHistoryData
        >,
      ),
      CachedLocationHistoryData,
      PrefetchHooks Function()
    >;
typedef $$CachedIdentityCapturesTableCreateCompanionBuilder =
    CachedIdentityCapturesCompanion Function({
      required int userId,
      required String captureKey,
      required int assignmentId,
      required double latitude,
      required double longitude,
      required double accuracy,
      required String capturedAt,
      required String gpsCapturedAt,
      required String challenge,
      required String consentedAt,
      required String fileName,
      required String contentType,
      required Uint8List bytes,
      required String sha256,
      Value<int?> mediaAssetId,
      Value<int?> verificationId,
      Value<int> attemptCount,
      Value<String?> lastError,
      required String createdAt,
      Value<int> rowid,
    });
typedef $$CachedIdentityCapturesTableUpdateCompanionBuilder =
    CachedIdentityCapturesCompanion Function({
      Value<int> userId,
      Value<String> captureKey,
      Value<int> assignmentId,
      Value<double> latitude,
      Value<double> longitude,
      Value<double> accuracy,
      Value<String> capturedAt,
      Value<String> gpsCapturedAt,
      Value<String> challenge,
      Value<String> consentedAt,
      Value<String> fileName,
      Value<String> contentType,
      Value<Uint8List> bytes,
      Value<String> sha256,
      Value<int?> mediaAssetId,
      Value<int?> verificationId,
      Value<int> attemptCount,
      Value<String?> lastError,
      Value<String> createdAt,
      Value<int> rowid,
    });

class $$CachedIdentityCapturesTableFilterComposer
    extends Composer<_$OfflineDatabase, $CachedIdentityCapturesTable> {
  $$CachedIdentityCapturesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get captureKey => $composableBuilder(
    column: $table.captureKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get accuracy => $composableBuilder(
    column: $table.accuracy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get gpsCapturedAt => $composableBuilder(
    column: $table.gpsCapturedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get challenge => $composableBuilder(
    column: $table.challenge,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get consentedAt => $composableBuilder(
    column: $table.consentedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get mediaAssetId => $composableBuilder(
    column: $table.mediaAssetId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get verificationId => $composableBuilder(
    column: $table.verificationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedIdentityCapturesTableOrderingComposer
    extends Composer<_$OfflineDatabase, $CachedIdentityCapturesTable> {
  $$CachedIdentityCapturesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get captureKey => $composableBuilder(
    column: $table.captureKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get accuracy => $composableBuilder(
    column: $table.accuracy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get gpsCapturedAt => $composableBuilder(
    column: $table.gpsCapturedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get challenge => $composableBuilder(
    column: $table.challenge,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get consentedAt => $composableBuilder(
    column: $table.consentedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get mediaAssetId => $composableBuilder(
    column: $table.mediaAssetId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get verificationId => $composableBuilder(
    column: $table.verificationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedIdentityCapturesTableAnnotationComposer
    extends Composer<_$OfflineDatabase, $CachedIdentityCapturesTable> {
  $$CachedIdentityCapturesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get captureKey => $composableBuilder(
    column: $table.captureKey,
    builder: (column) => column,
  );

  GeneratedColumn<int> get assignmentId => $composableBuilder(
    column: $table.assignmentId,
    builder: (column) => column,
  );

  GeneratedColumn<double> get latitude =>
      $composableBuilder(column: $table.latitude, builder: (column) => column);

  GeneratedColumn<double> get longitude =>
      $composableBuilder(column: $table.longitude, builder: (column) => column);

  GeneratedColumn<double> get accuracy =>
      $composableBuilder(column: $table.accuracy, builder: (column) => column);

  GeneratedColumn<String> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get gpsCapturedAt => $composableBuilder(
    column: $table.gpsCapturedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get challenge =>
      $composableBuilder(column: $table.challenge, builder: (column) => column);

  GeneratedColumn<String> get consentedAt => $composableBuilder(
    column: $table.consentedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => column);

  GeneratedColumn<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get bytes =>
      $composableBuilder(column: $table.bytes, builder: (column) => column);

  GeneratedColumn<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<int> get mediaAssetId => $composableBuilder(
    column: $table.mediaAssetId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get verificationId => $composableBuilder(
    column: $table.verificationId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$CachedIdentityCapturesTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $CachedIdentityCapturesTable,
          CachedIdentityCapture,
          $$CachedIdentityCapturesTableFilterComposer,
          $$CachedIdentityCapturesTableOrderingComposer,
          $$CachedIdentityCapturesTableAnnotationComposer,
          $$CachedIdentityCapturesTableCreateCompanionBuilder,
          $$CachedIdentityCapturesTableUpdateCompanionBuilder,
          (
            CachedIdentityCapture,
            BaseReferences<
              _$OfflineDatabase,
              $CachedIdentityCapturesTable,
              CachedIdentityCapture
            >,
          ),
          CachedIdentityCapture,
          PrefetchHooks Function()
        > {
  $$CachedIdentityCapturesTableTableManager(
    _$OfflineDatabase db,
    $CachedIdentityCapturesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedIdentityCapturesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$CachedIdentityCapturesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CachedIdentityCapturesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> userId = const Value.absent(),
                Value<String> captureKey = const Value.absent(),
                Value<int> assignmentId = const Value.absent(),
                Value<double> latitude = const Value.absent(),
                Value<double> longitude = const Value.absent(),
                Value<double> accuracy = const Value.absent(),
                Value<String> capturedAt = const Value.absent(),
                Value<String> gpsCapturedAt = const Value.absent(),
                Value<String> challenge = const Value.absent(),
                Value<String> consentedAt = const Value.absent(),
                Value<String> fileName = const Value.absent(),
                Value<String> contentType = const Value.absent(),
                Value<Uint8List> bytes = const Value.absent(),
                Value<String> sha256 = const Value.absent(),
                Value<int?> mediaAssetId = const Value.absent(),
                Value<int?> verificationId = const Value.absent(),
                Value<int> attemptCount = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedIdentityCapturesCompanion(
                userId: userId,
                captureKey: captureKey,
                assignmentId: assignmentId,
                latitude: latitude,
                longitude: longitude,
                accuracy: accuracy,
                capturedAt: capturedAt,
                gpsCapturedAt: gpsCapturedAt,
                challenge: challenge,
                consentedAt: consentedAt,
                fileName: fileName,
                contentType: contentType,
                bytes: bytes,
                sha256: sha256,
                mediaAssetId: mediaAssetId,
                verificationId: verificationId,
                attemptCount: attemptCount,
                lastError: lastError,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int userId,
                required String captureKey,
                required int assignmentId,
                required double latitude,
                required double longitude,
                required double accuracy,
                required String capturedAt,
                required String gpsCapturedAt,
                required String challenge,
                required String consentedAt,
                required String fileName,
                required String contentType,
                required Uint8List bytes,
                required String sha256,
                Value<int?> mediaAssetId = const Value.absent(),
                Value<int?> verificationId = const Value.absent(),
                Value<int> attemptCount = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                required String createdAt,
                Value<int> rowid = const Value.absent(),
              }) => CachedIdentityCapturesCompanion.insert(
                userId: userId,
                captureKey: captureKey,
                assignmentId: assignmentId,
                latitude: latitude,
                longitude: longitude,
                accuracy: accuracy,
                capturedAt: capturedAt,
                gpsCapturedAt: gpsCapturedAt,
                challenge: challenge,
                consentedAt: consentedAt,
                fileName: fileName,
                contentType: contentType,
                bytes: bytes,
                sha256: sha256,
                mediaAssetId: mediaAssetId,
                verificationId: verificationId,
                attemptCount: attemptCount,
                lastError: lastError,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $CachedIdentityCapturesTable,
                    CachedIdentityCapture
                  >(table),
                  BaseReferences<
                    _$OfflineDatabase,
                    $CachedIdentityCapturesTable,
                    CachedIdentityCapture
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedIdentityCapturesTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $CachedIdentityCapturesTable,
      CachedIdentityCapture,
      $$CachedIdentityCapturesTableFilterComposer,
      $$CachedIdentityCapturesTableOrderingComposer,
      $$CachedIdentityCapturesTableAnnotationComposer,
      $$CachedIdentityCapturesTableCreateCompanionBuilder,
      $$CachedIdentityCapturesTableUpdateCompanionBuilder,
      (
        CachedIdentityCapture,
        BaseReferences<
          _$OfflineDatabase,
          $CachedIdentityCapturesTable,
          CachedIdentityCapture
        >,
      ),
      CachedIdentityCapture,
      PrefetchHooks Function()
    >;
typedef $$CachedMessengerThreadsTableCreateCompanionBuilder =
    CachedMessengerThreadsCompanion Function({
      required int userId,
      required int threadId,
      required String payload,
      Value<int> rowid,
    });
typedef $$CachedMessengerThreadsTableUpdateCompanionBuilder =
    CachedMessengerThreadsCompanion Function({
      Value<int> userId,
      Value<int> threadId,
      Value<String> payload,
      Value<int> rowid,
    });

class $$CachedMessengerThreadsTableFilterComposer
    extends Composer<_$OfflineDatabase, $CachedMessengerThreadsTable> {
  $$CachedMessengerThreadsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get threadId => $composableBuilder(
    column: $table.threadId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedMessengerThreadsTableOrderingComposer
    extends Composer<_$OfflineDatabase, $CachedMessengerThreadsTable> {
  $$CachedMessengerThreadsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get threadId => $composableBuilder(
    column: $table.threadId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedMessengerThreadsTableAnnotationComposer
    extends Composer<_$OfflineDatabase, $CachedMessengerThreadsTable> {
  $$CachedMessengerThreadsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<int> get threadId =>
      $composableBuilder(column: $table.threadId, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);
}

class $$CachedMessengerThreadsTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $CachedMessengerThreadsTable,
          CachedMessengerThread,
          $$CachedMessengerThreadsTableFilterComposer,
          $$CachedMessengerThreadsTableOrderingComposer,
          $$CachedMessengerThreadsTableAnnotationComposer,
          $$CachedMessengerThreadsTableCreateCompanionBuilder,
          $$CachedMessengerThreadsTableUpdateCompanionBuilder,
          (
            CachedMessengerThread,
            BaseReferences<
              _$OfflineDatabase,
              $CachedMessengerThreadsTable,
              CachedMessengerThread
            >,
          ),
          CachedMessengerThread,
          PrefetchHooks Function()
        > {
  $$CachedMessengerThreadsTableTableManager(
    _$OfflineDatabase db,
    $CachedMessengerThreadsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedMessengerThreadsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$CachedMessengerThreadsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CachedMessengerThreadsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> userId = const Value.absent(),
                Value<int> threadId = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedMessengerThreadsCompanion(
                userId: userId,
                threadId: threadId,
                payload: payload,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int userId,
                required int threadId,
                required String payload,
                Value<int> rowid = const Value.absent(),
              }) => CachedMessengerThreadsCompanion.insert(
                userId: userId,
                threadId: threadId,
                payload: payload,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $CachedMessengerThreadsTable,
                    CachedMessengerThread
                  >(table),
                  BaseReferences<
                    _$OfflineDatabase,
                    $CachedMessengerThreadsTable,
                    CachedMessengerThread
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedMessengerThreadsTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $CachedMessengerThreadsTable,
      CachedMessengerThread,
      $$CachedMessengerThreadsTableFilterComposer,
      $$CachedMessengerThreadsTableOrderingComposer,
      $$CachedMessengerThreadsTableAnnotationComposer,
      $$CachedMessengerThreadsTableCreateCompanionBuilder,
      $$CachedMessengerThreadsTableUpdateCompanionBuilder,
      (
        CachedMessengerThread,
        BaseReferences<
          _$OfflineDatabase,
          $CachedMessengerThreadsTable,
          CachedMessengerThread
        >,
      ),
      CachedMessengerThread,
      PrefetchHooks Function()
    >;
typedef $$CachedMessengerMessagesTableCreateCompanionBuilder =
    CachedMessengerMessagesCompanion Function({
      required int userId,
      required int threadId,
      required String clientId,
      required String payload,
      Value<Uint8List?> photoBytes,
      Value<String?> photoMime,
      Value<bool> pending,
      required String createdAt,
      Value<int> rowid,
    });
typedef $$CachedMessengerMessagesTableUpdateCompanionBuilder =
    CachedMessengerMessagesCompanion Function({
      Value<int> userId,
      Value<int> threadId,
      Value<String> clientId,
      Value<String> payload,
      Value<Uint8List?> photoBytes,
      Value<String?> photoMime,
      Value<bool> pending,
      Value<String> createdAt,
      Value<int> rowid,
    });

class $$CachedMessengerMessagesTableFilterComposer
    extends Composer<_$OfflineDatabase, $CachedMessengerMessagesTable> {
  $$CachedMessengerMessagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get threadId => $composableBuilder(
    column: $table.threadId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get clientId => $composableBuilder(
    column: $table.clientId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get photoBytes => $composableBuilder(
    column: $table.photoBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get photoMime => $composableBuilder(
    column: $table.photoMime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get pending => $composableBuilder(
    column: $table.pending,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedMessengerMessagesTableOrderingComposer
    extends Composer<_$OfflineDatabase, $CachedMessengerMessagesTable> {
  $$CachedMessengerMessagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get threadId => $composableBuilder(
    column: $table.threadId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get clientId => $composableBuilder(
    column: $table.clientId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get photoBytes => $composableBuilder(
    column: $table.photoBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get photoMime => $composableBuilder(
    column: $table.photoMime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get pending => $composableBuilder(
    column: $table.pending,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedMessengerMessagesTableAnnotationComposer
    extends Composer<_$OfflineDatabase, $CachedMessengerMessagesTable> {
  $$CachedMessengerMessagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<int> get threadId =>
      $composableBuilder(column: $table.threadId, builder: (column) => column);

  GeneratedColumn<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<Uint8List> get photoBytes => $composableBuilder(
    column: $table.photoBytes,
    builder: (column) => column,
  );

  GeneratedColumn<String> get photoMime =>
      $composableBuilder(column: $table.photoMime, builder: (column) => column);

  GeneratedColumn<bool> get pending =>
      $composableBuilder(column: $table.pending, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$CachedMessengerMessagesTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $CachedMessengerMessagesTable,
          CachedMessengerMessage,
          $$CachedMessengerMessagesTableFilterComposer,
          $$CachedMessengerMessagesTableOrderingComposer,
          $$CachedMessengerMessagesTableAnnotationComposer,
          $$CachedMessengerMessagesTableCreateCompanionBuilder,
          $$CachedMessengerMessagesTableUpdateCompanionBuilder,
          (
            CachedMessengerMessage,
            BaseReferences<
              _$OfflineDatabase,
              $CachedMessengerMessagesTable,
              CachedMessengerMessage
            >,
          ),
          CachedMessengerMessage,
          PrefetchHooks Function()
        > {
  $$CachedMessengerMessagesTableTableManager(
    _$OfflineDatabase db,
    $CachedMessengerMessagesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedMessengerMessagesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$CachedMessengerMessagesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CachedMessengerMessagesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> userId = const Value.absent(),
                Value<int> threadId = const Value.absent(),
                Value<String> clientId = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<Uint8List?> photoBytes = const Value.absent(),
                Value<String?> photoMime = const Value.absent(),
                Value<bool> pending = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedMessengerMessagesCompanion(
                userId: userId,
                threadId: threadId,
                clientId: clientId,
                payload: payload,
                photoBytes: photoBytes,
                photoMime: photoMime,
                pending: pending,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int userId,
                required int threadId,
                required String clientId,
                required String payload,
                Value<Uint8List?> photoBytes = const Value.absent(),
                Value<String?> photoMime = const Value.absent(),
                Value<bool> pending = const Value.absent(),
                required String createdAt,
                Value<int> rowid = const Value.absent(),
              }) => CachedMessengerMessagesCompanion.insert(
                userId: userId,
                threadId: threadId,
                clientId: clientId,
                payload: payload,
                photoBytes: photoBytes,
                photoMime: photoMime,
                pending: pending,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $CachedMessengerMessagesTable,
                    CachedMessengerMessage
                  >(table),
                  BaseReferences<
                    _$OfflineDatabase,
                    $CachedMessengerMessagesTable,
                    CachedMessengerMessage
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedMessengerMessagesTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $CachedMessengerMessagesTable,
      CachedMessengerMessage,
      $$CachedMessengerMessagesTableFilterComposer,
      $$CachedMessengerMessagesTableOrderingComposer,
      $$CachedMessengerMessagesTableAnnotationComposer,
      $$CachedMessengerMessagesTableCreateCompanionBuilder,
      $$CachedMessengerMessagesTableUpdateCompanionBuilder,
      (
        CachedMessengerMessage,
        BaseReferences<
          _$OfflineDatabase,
          $CachedMessengerMessagesTable,
          CachedMessengerMessage
        >,
      ),
      CachedMessengerMessage,
      PrefetchHooks Function()
    >;

class $OfflineDatabaseManager {
  final _$OfflineDatabase _db;
  $OfflineDatabaseManager(this._db);
  $$CachedAssignmentListsTableTableManager get cachedAssignmentLists =>
      $$CachedAssignmentListsTableTableManager(_db, _db.cachedAssignmentLists);
  $$CachedProjectEnumeratorAssignmentsTableTableManager
  get cachedProjectEnumeratorAssignments =>
      $$CachedProjectEnumeratorAssignmentsTableTableManager(
        _db,
        _db.cachedProjectEnumeratorAssignments,
      );
  $$CachedUserSessionsTableTableManager get cachedUserSessions =>
      $$CachedUserSessionsTableTableManager(_db, _db.cachedUserSessions);
  $$CachedQuestionnairesTableTableManager get cachedQuestionnaires =>
      $$CachedQuestionnairesTableTableManager(_db, _db.cachedQuestionnaires);
  $$CachedInterviewDraftsTableTableManager get cachedInterviewDrafts =>
      $$CachedInterviewDraftsTableTableManager(_db, _db.cachedInterviewDrafts);
  $$CachedSubmissionOutboxTableTableManager get cachedSubmissionOutbox =>
      $$CachedSubmissionOutboxTableTableManager(
        _db,
        _db.cachedSubmissionOutbox,
      );
  $$CachedSubmittedInterviewsTableTableManager get cachedSubmittedInterviews =>
      $$CachedSubmittedInterviewsTableTableManager(
        _db,
        _db.cachedSubmittedInterviews,
      );
  $$CachedSubmittedInterviewMediaTableTableManager
  get cachedSubmittedInterviewMedia =>
      $$CachedSubmittedInterviewMediaTableTableManager(
        _db,
        _db.cachedSubmittedInterviewMedia,
      );
  $$CachedOfflineMediaTableTableManager get cachedOfflineMedia =>
      $$CachedOfflineMediaTableTableManager(_db, _db.cachedOfflineMedia);
  $$CachedAudioRecordingChunksTableTableManager
  get cachedAudioRecordingChunks =>
      $$CachedAudioRecordingChunksTableTableManager(
        _db,
        _db.cachedAudioRecordingChunks,
      );
  $$CachedLocationHistoryTableTableManager get cachedLocationHistory =>
      $$CachedLocationHistoryTableTableManager(_db, _db.cachedLocationHistory);
  $$CachedIdentityCapturesTableTableManager get cachedIdentityCaptures =>
      $$CachedIdentityCapturesTableTableManager(
        _db,
        _db.cachedIdentityCaptures,
      );
  $$CachedMessengerThreadsTableTableManager get cachedMessengerThreads =>
      $$CachedMessengerThreadsTableTableManager(
        _db,
        _db.cachedMessengerThreads,
      );
  $$CachedMessengerMessagesTableTableManager get cachedMessengerMessages =>
      $$CachedMessengerMessagesTableTableManager(
        _db,
        _db.cachedMessengerMessages,
      );
}
