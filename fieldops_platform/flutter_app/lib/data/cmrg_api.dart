import 'dart:async';
import 'dart:convert';

import 'interview_draft_store.dart';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'location_tracking.dart';
import 'messenger_socket_stub.dart'
    if (dart.library.io) 'messenger_socket_io.dart'
    as messenger_socket;
import 'models.dart';

class MediaUploadReceipt {
  const MediaUploadReceipt({
    required this.id,
    required this.name,
    required this.contentType,
    required this.sizeBytes,
    required this.sha256,
  });

  final int id;
  final String name;
  final String contentType;
  final int sizeBytes;
  final String sha256;
}

class LocationSyncReceipt {
  const LocationSyncReceipt({required this.accepted, required this.duplicates});

  final int accepted;
  final int duplicates;
}

abstract interface class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

class SecureTokenStore implements TokenStore {
  SecureTokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'cmrg_session_token';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _tokenKey);

  @override
  Future<void> write(String token) =>
      _storage.write(key: _tokenKey, value: token);

  @override
  Future<void> clear() => _storage.delete(key: _tokenKey);
}

class SecureApiBaseUrlStore {
  SecureApiBaseUrlStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _apiBaseUrlKey = 'cmrg_api_base_url';
  final FlutterSecureStorage _storage;

  Future<String?> read() => _storage.read(key: _apiBaseUrlKey);

  Future<void> write(String value) =>
      _storage.write(key: _apiBaseUrlKey, value: value);
}

class RegistrationResult {
  const RegistrationResult({this.user, required this.message});

  final UserProfile? user;
  final String message;
}

class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.isConnectivityFailure = false,
  });

  final String message;
  final int? statusCode;
  final bool isConnectivityFailure;

  @override
  String toString() => message;
}

class CmrgApi {
  static const maxQuestionnaireImportBytes = 20 * 1024 * 1024;
  static const maxMediaUploadBytes = 50 * 1024 * 1024;

  CmrgApi({
    required this.baseUri,
    required this.tokenStore,
    http.Client? client,
    SecureApiBaseUrlStore? apiBaseUrlStore,
  }) : _apiBaseUrlStore = apiBaseUrlStore ?? SecureApiBaseUrlStore(),
       _client = client ?? http.Client();

  Uri? baseUri;
  final SecureApiBaseUrlStore _apiBaseUrlStore;
  final TokenStore tokenStore;
  final http.Client _client;

  String? get configurationMessage {
    if (baseUri != null) return null;
    return 'The CMRG server address is not configured. Enter your Railway HTTPS URL below or build with API_BASE_URL.';
  }

  static Uri parseBaseUri(String value, {bool requireHttps = kReleaseMode}) {
    final parsed = Uri.tryParse(value.trim());
    if (parsed == null ||
        !parsed.hasAuthority ||
        parsed.host.isEmpty ||
        parsed.userInfo.isNotEmpty ||
        parsed.query.isNotEmpty ||
        parsed.fragment.isNotEmpty ||
        (parsed.scheme != 'http' && parsed.scheme != 'https') ||
        (requireHttps && parsed.scheme != 'https') ||
        !{'', '/', '/api', '/api/'}.contains(parsed.path)) {
      throw const FormatException(
        'Enter a valid server origin, such as https://your-service.up.railway.app.',
      );
    }
    return Uri(
      scheme: parsed.scheme,
      host: parsed.host,
      port: parsed.hasPort ? parsed.port : null,
      path: '/api/',
    );
  }

  Future<void> configureBaseUrl(String value) async {
    final parsed = parseBaseUri(value);
    await _apiBaseUrlStore.write(parsed.origin);
    baseUri = parsed;
  }

  Future<RegistrationResult> register({
    required String organizationName,
    required String organizationSlug,
    required String fullName,
    required String email,
    required String phone,
    required String password,
    String inviteCode = '',
  }) async {
    final response = await _request(
      'POST',
      'auth/register',
      authenticated: false,
      body: {
        'organization_name': organizationName.trim(),
        'organization_slug': organizationSlug.trim(),
        'full_name': fullName.trim(),
        'email': email.trim(),
        'phone': phone.trim(),
        'password': password,
        'invite_code': inviteCode.trim(),
        'role': 'enumerator',
      },
    );
    final data = _asMap(response, 'registration');
    final token = data['token'];
    final userData = data['user'];
    if (token is String && token.isNotEmpty && userData is Map) {
      await tokenStore.write(token);
      return RegistrationResult(
        user: UserProfile.fromJson(_asMap(userData, 'registered user')),
        message: data['message'] as String? ?? 'Workspace access granted.',
      );
    }
    return RegistrationResult(
      message: data['message'] as String? ??
          'Your request is waiting for workspace administrator approval.',
    );
  }

  Future<UserProfile> login({
    required String email,
    required String password,
    required bool rememberDevice,
  }) async {
    final response = await _request(
      'POST',
      'auth/login',
      authenticated: false,
      body: {
        'email': email.trim(),
        'password': password,
        'remember_device': rememberDevice,
      },
    );
    final data = _asMap(response, 'login');
    final token = data['token'];
    if (token is! String || token.isEmpty) {
      throw const ApiException('The server did not return a session token.');
    }
    final userData = _asMap(data['user'], 'login user');
    await tokenStore.write(token);
    return UserProfile.fromJson(userData);
  }

  Future<UserProfile?> restoreSession() async {
    final token = await tokenStore.read();
    if (token == null || token.isEmpty) return null;
    try {
      final response = await _request('GET', 'me');
      return UserProfile.fromJson(_asMap(response, 'current user'));
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await tokenStore.clear();
      }
      rethrow;
    }
  }

  Future<void> requestAccess(Map<String, Object?> details) async {
    await _request(
      'POST',
      'auth/access-requests',
      authenticated: false,
      body: details,
    );
  }

  Future<String> requestPasswordReset(String email) async {
    final response = await _request(
      'POST',
      'auth/password/forgot',
      authenticated: false,
      body: {'email': email.trim()},
    );
    return _asMap(response, 'password reset')['message'] as String? ??
        'If an active verified account matches that email, reset instructions will be sent.';
  }

  Future<void> logout() async {
    try {
      await _request('POST', 'auth/logout');
    } finally {
      await tokenStore.clear();
    }
  }

  Future<List<Assignment>> assignments() async {
    final response = await _request('GET', 'assignments');
    if (response is! List) {
      throw const ApiException(
        'The server returned an invalid assignment list.',
      );
    }
    return response
        .map((item) => Assignment.fromJson(_asMap(item, 'assignment')))
        .toList(growable: false);
  }

  Future<List<Map<String, dynamic>>> messengerThreads() async {
    final response = await _request('GET', 'messenger/threads');
    if (response is! List) {
      throw const ApiException(
        'The server returned an invalid dispatch thread list.',
      );
    }
    return response
        .map((item) => _asMap(item, 'dispatch thread'))
        .toList(growable: false);
  }

  Future<List<Map<String, dynamic>>> messengerMessages(
    int threadId, {
    int? afterId,
  }) async {
    final suffix = afterId == null ? '' : '?after_id=$afterId';
    final response = await _request(
      'GET',
      'messenger/threads/$threadId/messages$suffix',
    );
    if (response is! List) {
      throw const ApiException(
        'The server returned an invalid dispatch message list.',
      );
    }
    return response
        .map((item) => _asMap(item, 'dispatch message'))
        .toList(growable: false);
  }

  Future<Map<String, dynamic>> sendMessengerMessage({
    required int threadId,
    required String clientId,
    required String body,
    List<int>? photoBytes,
    String? photoMime,
    double? latitude,
    double? longitude,
    int? submissionId,
  }) async {
    if (threadId <= 0 ||
        !RegExp(r'^[A-Za-z0-9._:-]{8,100}$').hasMatch(clientId) ||
        (submissionId != null && submissionId <= 0) ||
        ((photoBytes == null) != (photoMime == null)) ||
        (photoBytes != null &&
            (photoBytes.isEmpty ||
                photoBytes.length > 2 * 1024 * 1024 ||
                !const {
                  'image/jpeg',
                  'image/png',
                  'image/webp',
                }.contains(photoMime))) ||
        ((latitude == null) != (longitude == null)) ||
        (latitude != null &&
            (!latitude.isFinite ||
                !longitude!.isFinite ||
                latitude < -90 ||
                latitude > 90 ||
                longitude < -180 ||
                longitude > 180)) ||
        (body.trim().isEmpty &&
            photoBytes == null &&
            latitude == null &&
            submissionId == null)) {
      throw ArgumentError('Dispatch message content is invalid.');
    }
    final payload = <String, Object?>{'client_id': clientId, 'body': body};
    if (photoBytes != null) {
      payload['photo_base64'] = base64Encode(photoBytes);
    }
    if (photoMime != null) {
      payload['photo_mime'] = photoMime;
    }
    if (latitude != null) {
      payload['latitude'] = latitude;
      payload['longitude'] = longitude;
    }
    if (submissionId != null) {
      payload['submission_id'] = submissionId;
    }
    final response = _asMap(
      await _request(
        'POST',
        'messenger/threads/$threadId/messages',
        body: payload,
      ),
      'dispatch message receipt',
    );
    if (response['thread_id'] != threadId ||
        response['client_id'] != clientId) {
      throw const ApiException(
        'The server returned a mismatched dispatch message receipt.',
        statusCode: 409,
      );
    }
    return response;
  }

  Future<void> markMessengerThreadRead(int threadId) async {
    await _request('POST', 'messenger/threads/$threadId/read');
  }

  Future<Uint8List> messengerPhotoBytes(String path) async {
    final uri = baseUri;
    if (uri == null) throw ApiException(configurationMessage!);
    if (!path.startsWith('/api/messenger/messages/')) {
      throw ArgumentError.value(path, 'path', 'Expected a dispatch photo URL.');
    }
    final request = http.Request(
      'GET',
      uri.resolve(path.replaceFirst('/api/', '')),
    )..headers['accept'] = 'image/jpeg,image/png,image/webp';
    final token = await tokenStore.read();
    if (token != null && token.isNotEmpty) {
      request.headers['authorization'] = 'Bearer $token';
    }
    try {
      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final decoded = _decodeResponse(response);
        throw ApiException(
          _errorMessage(decoded, response.body, response.statusCode),
          statusCode: response.statusCode,
        );
      }
      return response.bodyBytes;
    } on TimeoutException {
      throw const ApiException(
        'The CMRG server did not respond in time.',
        isConnectivityFailure: true,
      );
    } on http.ClientException catch (error) {
      throw ApiException(
        'Could not reach the CMRG server: ${error.message}',
        isConnectivityFailure: true,
      );
    }
  }

  Future<messenger_socket.MessengerLiveConnection> connectMessengerLive(
    int organizationId,
  ) async {
    if (organizationId <= 0) {
      throw ArgumentError.value(
        organizationId,
        'organizationId',
        'Must be a positive ID.',
      );
    }
    final token = await tokenStore.read();
    if (token == null || token.isEmpty) {
      throw const ApiException('Sign in before opening dispatch messages.');
    }
    final connection = await messenger_socket.connectMessengerLive(
      baseUri,
      organizationId,
      token,
    );
    if (connection == null) throw ApiException(configurationMessage!);
    return connection;
  }

  Future<List<IdentityVerification>> identityVerifications() async {
    final response = await _request('GET', 'identity-verifications');
    if (response is! List) {
      throw const ApiException(
        'The server returned an invalid identity review list.',
      );
    }
    try {
      return response
          .map(
            (item) => IdentityVerification.fromJson(
              _asMap(item, 'identity verification'),
            ),
          )
          .toList(growable: false);
    } on FormatException catch (error) {
      throw ApiException(error.message);
    }
  }

  Future<IdentityVerification> createIdentityVerification({
    required int assignmentId,
    required int mediaAssetId,
    required String uploadKey,
    required double latitude,
    required double longitude,
    required double accuracy,
    required DateTime capturedAt,
    required DateTime gpsCapturedAt,
    required String challenge,
    required DateTime consentedAt,
  }) async {
    final response = await _request(
      'POST',
      'identity-verifications',
      body: {
        'assignment_id': assignmentId,
        'media_asset_id': mediaAssetId,
        'upload_key': uploadKey,
        'latitude': latitude,
        'longitude': longitude,
        'accuracy': accuracy,
        'captured_at': capturedAt.toUtc().toIso8601String(),
        'gps_captured_at': gpsCapturedAt.toUtc().toIso8601String(),
        'challenge': challenge,
        'consent_given': true,
        'consented_at': consentedAt.toUtc().toIso8601String(),
      },
    );
    try {
      return IdentityVerification.fromJson(
        _asMap(response, 'created identity verification'),
      );
    } on FormatException catch (error) {
      throw ApiException(error.message);
    }
  }

  Future<IdentityVerification> submitIdentityVerification(int id) async {
    final response = await _request(
      'POST',
      'identity-verifications/$id/submit',
    );
    try {
      return IdentityVerification.fromJson(
        _asMap(response, 'submitted identity verification'),
      );
    } on FormatException catch (error) {
      throw ApiException(error.message);
    }
  }

  Future<IdentityVerification> cancelIdentityVerification(int id) async {
    final response = await _request(
      'POST',
      'identity-verifications/$id/cancel',
    );
    try {
      return IdentityVerification.fromJson(
        _asMap(response, 'cancelled identity verification'),
      );
    } on FormatException catch (error) {
      throw ApiException(error.message);
    }
  }

  Future<QuestionnaireVersion> assignedQuestionnaire(
    int formId,
    int versionId,
  ) async {
    final response = await _request('GET', 'forms/$formId/versions/$versionId');
    try {
      return QuestionnaireVersion.fromJson(_asMap(response, 'questionnaire'));
    } on FormatException catch (error) {
      throw ApiException(error.message);
    }
  }

  Future<Map<String, dynamic>> submitQuestionnaire({
    required int formId,
    required int versionId,
    int? assignmentId,
    required String instanceId,
    required Map<String, Object?> answers,
    required int durationSeconds,
    DateTime? startedAt,
    DateTime? finishedAt,
    DateTime? deviceSubmittedAt,
    int? elapsedDurationSeconds,
    int? activeDurationSeconds,
    int? pauseCount,
    List<InterviewTimingEvent> timingEvents = const [],
    double? latitude,
    double? longitude,
    double? gpsAccuracy,
    DateTime? gpsCapturedAt,
  }) async {
    final hasGpsMetadata =
        latitude != null ||
        longitude != null ||
        gpsAccuracy != null ||
        gpsCapturedAt != null;
    if (hasGpsMetadata &&
        (latitude == null ||
            longitude == null ||
            gpsAccuracy == null ||
            gpsCapturedAt == null ||
            !latitude.isFinite ||
            latitude < -90 ||
            latitude > 90 ||
            !longitude.isFinite ||
            longitude < -180 ||
            longitude > 180 ||
            !gpsAccuracy.isFinite ||
            gpsAccuracy < 0)) {
      throw ArgumentError('GPS submission metadata is incomplete or invalid.');
    }
    final response = await _request(
      'POST',
      'submissions',
      body: {
        'form_id': formId,
        'form_version_id': versionId,
        'assignment_id': ?assignmentId,
        'instance_id': instanceId,
        'answers': answers,
        'duration_seconds': durationSeconds,
        ...?(startedAt == null
            ? null
            : {'device_started_at': startedAt.toUtc().toIso8601String()}),
        ...?(finishedAt == null
            ? null
            : {'device_finished_at': finishedAt.toUtc().toIso8601String()}),
        ...?(deviceSubmittedAt == null
            ? null
            : {
                'device_submitted_at': deviceSubmittedAt
                    .toUtc()
                    .toIso8601String(),
              }),
        ...?(elapsedDurationSeconds == null
            ? null
            : {'elapsed_duration_seconds': elapsedDurationSeconds}),
        ...?(activeDurationSeconds == null
            ? null
            : {'active_duration_seconds': activeDurationSeconds}),
        ...?(pauseCount == null ? null : {'pause_count': pauseCount}),
        if (timingEvents.isNotEmpty)
          'timing_events': timingEvents.map((event) => event.toJson()).toList(),
        if (hasGpsMetadata) ...{
          'latitude': latitude,
          'longitude': longitude,
          'gps_accuracy': gpsAccuracy,
          'gps_captured_at': gpsCapturedAt!.toUtc().toIso8601String(),
        },
      },
    );
    final receipt = _asMap(response, 'submission receipt');
    if (receipt['id'] is! int) {
      throw const ApiException(
        'The server returned an invalid submission receipt.',
      );
    }
    return receipt;
  }

  Future<MediaUploadReceipt> uploadMedia({
    required String uploadKey,
    required String fileName,
    required String contentType,
    required List<int> bytes,
  }) async {
    final normalizedType = contentType.toLowerCase();
    if (!RegExp(r'^[A-Za-z0-9._:-]{1,100}$').hasMatch(uploadKey) ||
        fileName.trim().isEmpty ||
        fileName.contains('/') ||
        fileName.contains(r'\') ||
        bytes.isEmpty ||
        bytes.length > maxMediaUploadBytes) {
      throw ArgumentError('Media upload metadata or size is invalid.');
    }

    final uri = baseUri?.resolve('media');
    if (uri == null) throw ApiException(configurationMessage!);
    final request = http.MultipartRequest('POST', uri)
      ..headers['accept'] = 'application/json'
      ..fields['upload_key'] = uploadKey
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: fileName.trim(),
          contentType: MediaType.parse(normalizedType),
        ),
      );
    final token = await tokenStore.read();
    if (token != null && token.isNotEmpty) {
      request.headers['authorization'] = 'Bearer $token';
    }
    final response = _asMap(
      await _send(request, timeout: const Duration(minutes: 5)),
      'media upload receipt',
    );
    final id = response['id'];
    final name = response['name'];
    final responseType = response['content_type'];
    final size = response['size_bytes'];
    final digest = response['sha256'];
    final expectedDigest = sha256.convert(bytes).toString();
    if (id is! int ||
        id <= 0 ||
        name is! String ||
        responseType != normalizedType ||
        size != bytes.length ||
        digest != expectedDigest) {
      throw ApiException(
        'The server media receipt failed size or SHA-256 verification.',
        statusCode: 409,
      );
    }
    return MediaUploadReceipt(
      id: id,
      name: name,
      contentType: normalizedType,
      sizeBytes: bytes.length,
      sha256: expectedDigest,
    );
  }

  Future<void> sendLiveLocation(LocationSample sample) async {
    final response = _asMap(
      await _request('POST', 'location', body: sample.toApiJson()),
      'location receipt',
    );
    if (response['ok'] != true) {
      throw ApiException(
        response['message'] as String? ??
            'The server did not accept this location update.',
        statusCode: response['tracking_enabled'] == false ? 403 : null,
      );
    }
  }

  Future<LocationSyncReceipt> syncLocationHistory(
    List<LocationSample> samples,
  ) async {
    if (samples.isEmpty || samples.length > 100) {
      throw ArgumentError(
        'Location sync batches must contain 1 to 100 points.',
      );
    }
    final response = _asMap(
      await _request(
        'POST',
        'location/sync',
        body: {'points': samples.map((sample) => sample.toApiJson()).toList()},
      ),
      'location history receipt',
    );
    if (response['ok'] != true || response['tracking_enabled'] != true) {
      throw ApiException(
        response['message'] as String? ??
            'Location sharing is paused for this account.',
        statusCode: response['tracking_enabled'] == false ? 403 : null,
      );
    }
    final accepted = response['accepted'];
    final duplicates = response['duplicates'];
    if (accepted is! int ||
        duplicates is! int ||
        accepted < 0 ||
        duplicates < 0 ||
        accepted + duplicates != samples.length) {
      throw const ApiException(
        'The server returned an incomplete location synchronization receipt.',
      );
    }
    return LocationSyncReceipt(accepted: accepted, duplicates: duplicates);
  }

  Future<bool> updateTrackingPreference(bool enabled) async {
    final response = _asMap(
      await _request('PATCH', 'me/tracking', body: {'enabled': enabled}),
      'tracking preference',
    );
    if (response['tracking_enabled'] is! bool) {
      throw const ApiException(
        'The server returned an invalid tracking preference.',
      );
    }
    return response['tracking_enabled'] as bool;
  }

  Future<Map<String, dynamic>> projectBoundary(int projectId) async {
    final response = _asMap(
      await _request('GET', 'projects/$projectId/boundary'),
      'project boundary',
    );
    if (response['project_id'] != projectId ||
        response['enforced'] is! bool ||
        (response['geojson'] != null && response['geojson'] is! Map)) {
      throw const ApiException(
        'The server returned an invalid project boundary.',
      );
    }
    return response;
  }

  Future<ProjectPage> projects({int offset = 0, int limit = 50}) async {
    final response = await _request(
      'GET',
      'projects?offset=$offset&limit=$limit',
    );
    if (response is! Map<String, dynamic>) {
      throw const ApiException('The server returned an invalid project list.');
    }
    try {
      return ProjectPage.fromJson(response);
    } on FormatException catch (error) {
      throw ApiException(error.message);
    }
  }

  Future<Project> createProject({
    required String name,
    required String description,
    String? projectCode,
    String clientName = '',
    String clientOrganization = '',
    String clientContact = '',
    String objectives = '',
    String? startDate,
    String? endDate,
  }) async {
    final body = <String, Object?>{
      'name': name.trim(),
      'description': description.trim(),
      'client_name': clientName.trim(),
      'client_organization': clientOrganization.trim(),
      'client_contact': clientContact.trim(),
      'objectives': objectives.trim(),
      'start_date': startDate,
      'end_date': endDate,
    };
    if (projectCode != null && projectCode.trim().isNotEmpty) {
      body['project_code'] = projectCode.trim();
    }
    final response = await _request('POST', 'projects', body: body);
    return Project.fromJson(_asMap(response, 'project'));
  }

  Future<List<QuestionnaireVersion>> projectQuestionnaires(
    int projectId,
  ) async {
    final response = await _request('GET', 'projects/$projectId/forms');
    if (response is! List) {
      throw const ApiException(
        'The server returned an invalid project questionnaire list.',
      );
    }
    try {
      return response
          .map(
            (item) => QuestionnaireVersion.fromJson(
              _asMap(item, 'project questionnaire'),
            ),
          )
          .toList(growable: false);
    } on FormatException catch (error) {
      throw ApiException(error.message);
    }
  }

  Future<List<ProjectEnumerator>> projectEnumerators(int projectId) async {
    final response = await _request('GET', 'projects/$projectId/enumerators');
    if (response is! List) {
      throw const ApiException(
        'The server returned an invalid project enumerator list.',
      );
    }
    try {
      return response
          .map(
            (item) =>
                ProjectEnumerator.fromJson(_asMap(item, 'project enumerator')),
          )
          .toList(growable: false);
    } on FormatException catch (error) {
      throw ApiException(error.message);
    }
  }

  Future<QuestionnaireDraftRecord> createQuestionnaire({
    required int projectId,
    required String title,
    required Map<String, dynamic> schema,
  }) async {
    final response = await _request(
      'POST',
      'forms',
      body: {'title': title.trim(), 'schema': schema, 'project_id': projectId},
    );
    try {
      return QuestionnaireDraftRecord.fromJson(
        _asMap(response, 'created questionnaire draft'),
      );
    } on FormatException catch (error) {
      throw ApiException(error.message);
    }
  }

  Future<QuestionnaireDraftRecord> importQuestionnaire({
    required int projectId,
    required String filename,
    required List<int> bytes,
  }) async {
    final extension = filename.split('.').last.toLowerCase();
    if (!const {'xlsx', 'xls', 'csv'}.contains(extension)) {
      throw const ApiException('Choose an .xlsx, .xls, or .csv questionnaire.');
    }
    if (bytes.isEmpty) {
      throw const ApiException('The selected questionnaire file is empty.');
    }
    if (bytes.length > maxQuestionnaireImportBytes) {
      throw const ApiException('Questionnaire files must be 20 MB or smaller.');
    }

    final uri = baseUri?.resolve('forms/import');
    if (uri == null) throw ApiException(configurationMessage!);
    final request = http.MultipartRequest('POST', uri)
      ..headers['accept'] = 'application/json'
      ..fields['project_id'] = projectId.toString()
      ..files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: filename),
      );
    final token = await tokenStore.read();
    if (token != null && token.isNotEmpty) {
      request.headers['authorization'] = 'Bearer $token';
    }
    final response = await _send(request);
    try {
      return QuestionnaireDraftRecord.fromJson(
        _asMap(response, 'imported questionnaire draft'),
      );
    } on FormatException catch (error) {
      throw ApiException(error.message);
    }
  }

  Future<List<QuestionnaireDraftRecord>> questionnaireDrafts() async {
    final response = await _request('GET', 'questionnaire-drafts');
    if (response is! List) {
      throw const ApiException(
        'The server returned an invalid questionnaire draft list.',
      );
    }
    try {
      return response
          .map(
            (item) => QuestionnaireDraftRecord.fromJson(
              _asMap(item, 'questionnaire draft'),
            ),
          )
          .toList(growable: false);
    } on FormatException catch (error) {
      throw ApiException(error.message);
    }
  }

  Future<QuestionnaireDraftRecord> submitQuestionnaireDraft(int draftId) async {
    final response = await _request(
      'POST',
      'questionnaire-drafts/$draftId/submit',
    );
    try {
      return QuestionnaireDraftRecord.fromJson(
        _asMap(response, 'submitted questionnaire draft'),
      );
    } on FormatException catch (error) {
      throw ApiException(error.message);
    }
  }

  Future<QuestionnaireDraftRecord> reviewQuestionnaireDraft(
    int draftId, {
    String? requestChangesNote,
  }) async {
    final requestChanges = requestChangesNote != null;
    final response = await _request(
      'POST',
      'questionnaire-drafts/$draftId/${requestChanges ? 'request-changes' : 'approve'}',
      body: requestChanges ? {'note': requestChangesNote} : null,
    );
    try {
      return QuestionnaireDraftRecord.fromJson(
        _asMap(response, 'reviewed questionnaire draft'),
      );
    } on FormatException catch (error) {
      throw ApiException(error.message);
    }
  }

  Future<QuestionnaireDraftRecord> publishQuestionnaireDraft(
    int draftId,
  ) async {
    final response = _asMap(
      await _request('POST', 'questionnaire-drafts/$draftId/publish'),
      'published questionnaire draft',
    );
    try {
      return QuestionnaireDraftRecord.fromJson(
        _asMap(response['draft'], 'published questionnaire draft state'),
      );
    } on FormatException catch (error) {
      throw ApiException(error.message);
    }
  }

  Future<void> createAssignment({
    required int projectId,
    required int formId,
    required int enumeratorId,
    required int targetCount,
    DateTime? dueAt,
  }) async {
    await _request(
      'POST',
      'projects/$projectId/assignments',
      body: {
        'form_id': formId,
        'enumerator_id': enumeratorId,
        'target_count': targetCount,
        'due_at': dueAt?.toUtc().toIso8601String(),
      },
    );
  }

  Future<Project> updateProject(
    int projectId, {
    String? name,
    String? description,
    String? status,
    String? clientName,
    String? clientOrganization,
    String? clientContact,
    String? objectives,
    String? startDate,
    String? endDate,
  }) async {
    final body = <String, Object?>{};
    if (name != null) body['name'] = name.trim();
    if (description != null) body['description'] = description.trim();
    if (status != null) body['status'] = status;
    if (clientName != null) body['client_name'] = clientName.trim();
    if (clientOrganization != null) {
      body['client_organization'] = clientOrganization.trim();
    }
    if (clientContact != null) body['client_contact'] = clientContact.trim();
    if (objectives != null) body['objectives'] = objectives.trim();
    if (startDate != null) body['start_date'] = startDate;
    if (endDate != null) body['end_date'] = endDate;
    if (body.isEmpty) {
      throw const ApiException('Provide a project field to update.');
    }
    final response = await _request('PATCH', 'projects/$projectId', body: body);
    return Project.fromJson(_asMap(response, 'project'));
  }

  Future<void> updateAssignment(
    int assignmentId, {
    String? status,
    int? targetCount,
    String? instructions,
  }) async {
    final body = <String, Object?>{};
    if (status != null) body['status'] = status;
    if (targetCount != null) body['target_count'] = targetCount;
    if (instructions != null) body['instructions'] = instructions;
    await _request('PATCH', 'assignments/$assignmentId', body: body);
  }

  Future<void> acknowledgeInstructions(int assignmentId) async {
    await _request('POST', 'assignments/$assignmentId/acknowledge');
  }

  Future<dynamic> _request(
    String method,
    String path, {
    bool authenticated = true,
    Map<String, Object?>? body,
  }) async {
    final uri = baseUri;
    if (uri == null) {
      throw ApiException(configurationMessage!);
    }

    final request = http.Request(method, uri.resolve(path));
    request.headers['accept'] = 'application/json';
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    if (authenticated) {
      final token = await tokenStore.read();
      if (token != null && token.isNotEmpty) {
        request.headers['authorization'] = 'Bearer $token';
      }
    }

    return _send(request);
  }

  Future<dynamic> _send(
    http.BaseRequest request, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    try {
      final streamed = await _client.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed);
      final decoded = _decodeResponse(response);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          _errorMessage(decoded, response.body, response.statusCode),
          statusCode: response.statusCode,
        );
      }
      return decoded;
    } on TimeoutException {
      throw const ApiException(
        'The CMRG server did not respond in time.',
        isConnectivityFailure: true,
      );
    } on http.ClientException catch (error) {
      throw ApiException(
        'Could not reach the CMRG server: ${error.message}',
        isConnectivityFailure: true,
      );
    }
  }

  dynamic _decodeResponse(http.Response response) {
    if (response.body.isEmpty) return null;
    try {
      return jsonDecode(response.body);
    } on FormatException {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        throw ApiException(
          'The server returned an unreadable response.',
          statusCode: response.statusCode,
        );
      }
      return response.body;
    }
  }

  String _errorMessage(dynamic decoded, String rawBody, int statusCode) {
    if (decoded is Map<String, dynamic>) {
      final detail = decoded['detail'] ?? decoded['message'];
      if (detail is String && detail.trim().isNotEmpty) return detail;
      if (detail is List) {
        final messages = detail
            .whereType<Map<String, dynamic>>()
            .map((item) => item['msg'])
            .whereType<String>()
            .toList();
        if (messages.isNotEmpty) return messages.join('\n');
      }
    }
    if (decoded is String && decoded.trim().isNotEmpty) return decoded;
    if (rawBody.trim().isNotEmpty) return rawBody;
    return 'The request failed (HTTP $statusCode).';
  }

  Map<String, dynamic> _asMap(dynamic value, String context) {
    if (value is Map<String, dynamic>) return value;
    throw ApiException('The server returned invalid $context data.');
  }
}
