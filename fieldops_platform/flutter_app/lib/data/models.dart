class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.department,
    required this.organizationName,
    this.trackingEnabled = false,
    this.organizationId = 0,
  });

  final int id;
  final String name;
  final String email;
  final String role;
  final String department;
  final String organizationName;
  final bool trackingEnabled;
  final int organizationId;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'role': role,
    'department': department,
    'tracking_enabled': trackingEnabled,
    'organization': {'id': organizationId, 'name': organizationName},
  };

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final organization = json['organization'];
    return UserProfile(
      id: _requiredInt(json, 'id'),
      name: _requiredString(json, 'name'),
      email: _requiredString(json, 'email'),
      role: _requiredString(json, 'role'),
      department: json['department'] as String? ?? '',
      organizationName: organization is Map<String, dynamic>
          ? organization['name'] as String? ?? 'CMRG'
          : 'CMRG',
      trackingEnabled: json['tracking_enabled'] is bool
          ? json['tracking_enabled'] as bool
          : false,
      organizationId: organization is Map<String, dynamic>
          ? organization['id'] as int? ?? 0
          : 0,
    );
  }
}

class Assignment {
  const Assignment({
    required this.id,
    required this.projectId,
    required this.formId,
    required this.formVersionId,
    required this.enumeratorId,
    required this.status,
    required this.targetCount,
    required this.instructions,
    required this.instructionsAcknowledgedAt,
    required this.projectName,
    required this.formTitle,
    required this.enumeratorName,
    this.formVersionNumber,
    this.dueAt,
  });

  final int id;
  final int projectId;
  final int formId;
  final int? formVersionId;
  final int enumeratorId;
  final String status;
  final int targetCount;
  final String instructions;
  final DateTime? instructionsAcknowledgedAt;
  final String projectName;
  final String formTitle;
  final String enumeratorName;
  final int? formVersionNumber;
  final DateTime? dueAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'project_id': projectId,
    'form_id': formId,
    'form_version_id': formVersionId,
    'enumerator_id': enumeratorId,
    'status': status,
    'target_count': targetCount,
    'instructions': instructions,
    'instructions_acknowledged_at': instructionsAcknowledgedAt
        ?.toIso8601String(),
    'project_name': projectName,
    'form_title': formTitle,
    'enumerator_name': enumeratorName,
    'form_version_number': formVersionNumber,
    'due_at': dueAt?.toUtc().toIso8601String(),
  };

  factory Assignment.fromJson(Map<String, dynamic> json) {
    return Assignment(
      id: _requiredInt(json, 'id'),
      projectId: _requiredInt(json, 'project_id'),
      formId: _requiredInt(json, 'form_id'),
      formVersionId: _optionalInt(json['form_version_id']),
      enumeratorId: _requiredInt(json, 'enumerator_id'),
      status: _requiredString(json, 'status'),
      targetCount: _requiredInt(json, 'target_count'),
      instructions: json['instructions'] as String? ?? '',
      instructionsAcknowledgedAt: DateTime.tryParse(
        json['instructions_acknowledged_at'] as String? ?? '',
      ),
      projectName: json['project_name'] as String? ?? '',
      formTitle: json['form_title'] as String? ?? '',
      enumeratorName: json['enumerator_name'] as String? ?? '',
      formVersionNumber: _optionalInt(json['form_version_number']),
      dueAt: DateTime.tryParse(json['due_at'] as String? ?? ''),
    );
  }
}

class IdentityVerification {
  const IdentityVerification({
    required this.id,
    required this.assignmentId,
    required this.enumeratorId,
    required this.mediaAssetId,
    required this.status,
    required this.challenge,
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.capturedAt,
    required this.gpsCapturedAt,
    required this.createdAt,
    this.enumeratorName = '',
    this.mediaSha256,
    this.submittedAt,
    this.reviewedAt,
    this.reviewedBy,
    this.reviewNote = '',
  });

  final int id;
  final int assignmentId;
  final int enumeratorId;
  final int mediaAssetId;
  final String status;
  final String challenge;
  final double latitude;
  final double longitude;
  final double accuracy;
  final DateTime capturedAt;
  final DateTime gpsCapturedAt;
  final DateTime createdAt;
  final String enumeratorName;
  final String? mediaSha256;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
  final int? reviewedBy;
  final String reviewNote;

  factory IdentityVerification.fromJson(Map<String, dynamic> json) {
    DateTime timestamp(String field) {
      final parsed = DateTime.tryParse(_requiredString(json, field));
      if (parsed == null) {
        throw FormatException('The identity record has an invalid $field.');
      }
      return parsed;
    }

    return IdentityVerification(
      id: _requiredInt(json, 'id'),
      assignmentId: _requiredInt(json, 'assignment_id'),
      enumeratorId: _requiredInt(json, 'enumerator_id'),
      mediaAssetId: _requiredInt(json, 'media_asset_id'),
      status: _requiredString(json, 'status'),
      challenge: _requiredString(json, 'challenge'),
      latitude: _requiredDouble(json, 'latitude'),
      longitude: _requiredDouble(json, 'longitude'),
      accuracy: _requiredDouble(json, 'accuracy'),
      capturedAt: timestamp('captured_at'),
      gpsCapturedAt: timestamp('gps_captured_at'),
      createdAt: timestamp('created_at'),
      enumeratorName: json['enumerator_name'] as String? ?? '',
      mediaSha256: json['media_sha256'] as String?,
      submittedAt: DateTime.tryParse(json['submitted_at'] as String? ?? ''),
      reviewedAt: DateTime.tryParse(json['reviewed_at'] as String? ?? ''),
      reviewedBy: _optionalInt(json['reviewed_by']),
      reviewNote: json['review_note'] as String? ?? '',
    );
  }
}

class QuestionnaireVersion {
  const QuestionnaireVersion({
    required this.id,
    required this.versionId,
    required this.versionNumber,
    required this.title,
    required this.schema,
    required this.geofenceEnabled,
    this.targetLatitude,
    this.targetLongitude,
    this.radiusMeters,
  });

  final int id;
  final int versionId;
  final int versionNumber;
  final String title;
  final Map<String, dynamic> schema;
  final bool geofenceEnabled;
  final double? targetLatitude;
  final double? targetLongitude;
  final double? radiusMeters;

  Map<String, Object?> toJson() => {
    'id': id,
    'version_id': versionId,
    'version_number': versionNumber,
    'title': title,
    'schema': schema,
    'geofence_enabled': geofenceEnabled,
    'target_lat': targetLatitude,
    'target_lon': targetLongitude,
    'radius_m': radiusMeters,
  };

  factory QuestionnaireVersion.fromJson(Map<String, dynamic> json) {
    final schema = _requiredMap(json['schema'], 'questionnaire schema');
    if (schema['fields'] is! List || schema['groups'] is! List) {
      throw const FormatException(
        'The server returned a questionnaire with an invalid schema structure.',
      );
    }
    return QuestionnaireVersion(
      id: _requiredInt(json, 'id'),
      versionId: _requiredInt(json, 'version_id'),
      versionNumber: _requiredInt(json, 'version_number'),
      title: _requiredString(json, 'title'),
      schema: schema,
      geofenceEnabled: json['geofence_enabled'] as bool? ?? false,
      targetLatitude: _optionalDouble(json['target_lat']),
      targetLongitude: _optionalDouble(json['target_lon']),
      radiusMeters: _optionalDouble(json['radius_m']),
    );
  }
}

class QuestionnaireDraftRecord {
  const QuestionnaireDraftRecord({
    required this.id,
    required this.title,
    required this.schema,
    required this.projectId,
    required this.baseVersionId,
    required this.status,
    required this.reviewNote,
    required this.createdBy,
    required this.publishedVersionId,
  });

  final int id;
  final String title;
  final Map<String, dynamic> schema;
  final int? projectId;
  final int? baseVersionId;
  final String status;
  final String reviewNote;
  final int createdBy;
  final int? publishedVersionId;

  factory QuestionnaireDraftRecord.fromJson(Map<String, dynamic> json) {
    return QuestionnaireDraftRecord(
      id: _requiredInt(json, 'id'),
      title: _requiredString(json, 'title'),
      schema: _requiredMap(json['schema'], 'questionnaire draft schema'),
      projectId: _optionalInt(json['project_id']),
      baseVersionId: _optionalInt(json['base_version_id']),
      status: _requiredString(json, 'status'),
      reviewNote: json['review_note'] as String? ?? '',
      createdBy: _requiredInt(json, 'created_by'),
      publishedVersionId: _optionalInt(json['published_version_id']),
    );
  }
}

class Project {
  const Project({
    required this.id,
    required this.projectCode,
    required this.name,
    required this.description,
    required this.status,
    required this.createdAt,
    this.clientName = '',
    this.clientOrganization = '',
    this.clientContact = '',
    this.objectives = '',
    this.startDate,
    this.endDate,
  });

  final int id;
  final String projectCode;
  final String name;
  final String description;
  final String status;
  final DateTime? createdAt;
  final String clientName;
  final String clientOrganization;
  final String clientContact;
  final String objectives;
  final DateTime? startDate;
  final DateTime? endDate;

  factory Project.fromJson(Map<String, dynamic> json) {
    return Project(
      id: _requiredInt(json, 'id'),
      projectCode: _requiredString(json, 'project_code'),
      name: _requiredString(json, 'name'),
      description: json['description'] as String? ?? '',
      status: _requiredString(json, 'status'),
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
      clientName: json['client_name'] as String? ?? '',
      clientOrganization: json['client_organization'] as String? ?? '',
      clientContact: json['client_contact'] as String? ?? '',
      objectives: json['objectives'] as String? ?? '',
      startDate: DateTime.tryParse(json['start_date'] as String? ?? ''),
      endDate: DateTime.tryParse(json['end_date'] as String? ?? ''),
    );
  }
}

class ProjectPage {
  const ProjectPage({
    required this.items,
    required this.total,
    required this.offset,
    required this.limit,
  });

  final List<Project> items;
  final int total;
  final int offset;
  final int limit;

  factory ProjectPage.fromJson(Map<String, dynamic> json) {
    final items = json['items'];
    if (items is! List) {
      throw const FormatException(
        'The server returned an invalid project list.',
      );
    }
    return ProjectPage(
      items: items
          .map((item) => Project.fromJson(_requiredMap(item, 'project')))
          .toList(growable: false),
      total: _requiredInt(json, 'total'),
      offset: _requiredInt(json, 'offset'),
      limit: _requiredInt(json, 'limit'),
    );
  }
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String && value.isNotEmpty) return value;
  throw FormatException('The server response is missing "$key".');
}

Map<String, dynamic> _requiredMap(Object? value, String context) {
  if (value is Map<String, dynamic>) return value;
  throw FormatException('The server returned invalid $context data.');
}

class ProjectEnumerator {
  const ProjectEnumerator({
    required this.id,
    required this.name,
    required this.email,
  });

  final int id;
  final String name;
  final String email;

  factory ProjectEnumerator.fromJson(Map<String, dynamic> json) {
    return ProjectEnumerator(
      id: _requiredInt(json, 'id'),
      name: _requiredString(json, 'name'),
      email: _requiredString(json, 'email'),
    );
  }
}

int _requiredInt(Map<String, dynamic> json, String key) {
  final value = _optionalInt(json[key]);
  if (value != null) return value;
  throw FormatException('The server response contains an invalid "$key".');
}

double _requiredDouble(Map<String, dynamic> json, String key) {
  final value = _optionalDouble(json[key]);
  if (value != null && value.isFinite) return value;
  throw FormatException('The server response contains an invalid "$key".');
}

int? _optionalInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

double? _optionalDouble(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}
