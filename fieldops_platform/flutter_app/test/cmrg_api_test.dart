import 'dart:convert';

import 'package:cmrg_data_collect/data/cmrg_api.dart';
import 'package:cmrg_data_collect/data/interview_draft_store.dart';
import 'package:cmrg_data_collect/data/location_tracking.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class MemoryTokenStore implements TokenStore {
  MemoryTokenStore(this.token);

  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String value) async => token = value;

  @override
  Future<void> clear() async => token = null;
}

bool _containsBytes(List<int> source, List<int> target) {
  for (var start = 0; start <= source.length - target.length; start++) {
    var matches = true;
    for (var index = 0; index < target.length; index++) {
      if (source[start + index] != target[index]) {
        matches = false;
        break;
      }
    }
    if (matches) return true;
  }
  return false;
}

void main() {
  test('server URL input is normalized to the API root', () {
    expect(
      CmrgApi.parseBaseUri('https://cmrg.example').toString(),
      'https://cmrg.example/api/',
    );
    expect(
      CmrgApi.parseBaseUri('https://cmrg.example/api').toString(),
      'https://cmrg.example/api/',
    );
  });

  test('release server URL rejects insecure or ambiguous origins', () {
    for (final value in [
      'http://cmrg.example',
      'https://user:password@cmrg.example',
      'https://cmrg.example/api/v1',
      'https://cmrg.example/?redirect=elsewhere',
    ]) {
      expect(
        () => CmrgApi.parseBaseUri(value, requireHttps: true),
        throwsFormatException,
      );
    }
  });

  test('project directory uses the existing paginated API contract', () async {
    final tokenStore = MemoryTokenStore('session-token');
    final api = CmrgApi(
      baseUri: Uri.parse('https://cmrg.example/api/'),
      tokenStore: tokenStore,
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/projects');
        expect(request.url.queryParameters, {'offset': '25', 'limit': '50'});
        expect(request.headers['authorization'], 'Bearer session-token');
        return http.Response(
          jsonEncode({
            'items': [
              {
                'id': 8,
                'project_code': 'PILOT_8',
                'name': 'Community Pilot',
                'description': 'North zone',
                'status': 'draft',
                'created_at': '2026-11-18T10:00:00+00:00',
              },
            ],
            'total': 26,
            'offset': 25,
            'limit': 50,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final page = await api.projects(offset: 25);

    expect(page.total, 26);
    expect(page.items.single.projectCode, 'PILOT_8');
    expect(page.items.single.status, 'draft');
  });

  test('project creation posts only the supported project fields', () async {
    final tokenStore = MemoryTokenStore('session-token');
    final api = CmrgApi(
      baseUri: Uri.parse('https://cmrg.example/api/'),
      tokenStore: tokenStore,
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/projects');
        expect(request.headers['authorization'], 'Bearer session-token');
        expect(jsonDecode(request.body), {
          'name': 'Community Pilot',
          'description': 'North zone',
          'client_name': '',
          'client_organization': '',
          'client_contact': '',
          'objectives': '',
          'start_date': null,
          'end_date': null,
          'project_code': 'PILOT_8',
        });
        return http.Response(
          jsonEncode({
            'id': 8,
            'project_code': 'PILOT_8',
            'name': 'Community Pilot',
            'description': 'North zone',
            'status': 'draft',
            'created_at': '2026-11-18T10:00:00+00:00',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final project = await api.createProject(
      name: ' Community Pilot ',
      projectCode: ' PILOT_8 ',
      description: ' North zone ',
    );

    expect(project.id, 8);
    expect(project.name, 'Community Pilot');
  });

  test('project status updates use the existing patch endpoint', () async {
    final api = CmrgApi(
      baseUri: Uri.parse('https://cmrg.example/api/'),
      tokenStore: MemoryTokenStore('session-token'),
      client: MockClient((request) async {
        expect(request.method, 'PATCH');
        expect(request.url.path, '/api/projects/8');
        expect(jsonDecode(request.body), {'status': 'active'});
        return http.Response(
          jsonEncode({
            'id': 8,
            'project_code': 'PILOT_8',
            'name': 'Community Pilot',
            'description': 'North zone',
            'status': 'active',
            'created_at': '2026-11-18T10:00:00+00:00',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final project = await api.updateProject(8, status: 'active');

    expect(project.status, 'active');
  });

  test(
    'project questionnaires use the existing project forms endpoint',
    () async {
      final api = CmrgApi(
        baseUri: Uri.parse('https://cmrg.example/api/'),
        tokenStore: MemoryTokenStore('session-token'),
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/api/projects/8/forms');
          expect(request.headers['authorization'], 'Bearer session-token');
          return http.Response(
            jsonEncode([
              {
                'id': 5,
                'title': 'Household Questionnaire',
                'schema': {'fields': [], 'groups': []},
                'version_id': 12,
                'version_number': 2,
                'project_id': 8,
                'active': true,
                'geofence_enabled': false,
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final questionnaires = await api.projectQuestionnaires(8);

      expect(questionnaires.single.id, 5);
      expect(questionnaires.single.versionId, 12);
    },
  );

  test('project enumerator directory uses the project-scoped API', () async {
    final api = CmrgApi(
      baseUri: Uri.parse('https://cmrg.example/api/'),
      tokenStore: MemoryTokenStore('session-token'),
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/projects/8/enumerators');
        expect(request.headers['authorization'], 'Bearer session-token');
        return http.Response(
          '[{"id":42,"name":"Field Enumerator","email":"field@example.org"}]',
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final enumerators = await api.projectEnumerators(8);

    expect(enumerators.single.id, 42);
    expect(enumerators.single.name, 'Field Enumerator');
  });

  test('assignment creation posts only supported assignment fields', () async {
    final api = CmrgApi(
      baseUri: Uri.parse('https://cmrg.example/api/'),
      tokenStore: MemoryTokenStore('session-token'),
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/projects/8/assignments');
        expect(request.headers['authorization'], 'Bearer session-token');
        expect(jsonDecode(request.body), {
          'form_id': 5,
          'enumerator_id': 42,
          'target_count': 30,
          'due_at': null,
        });
        return http.Response('{"id":91}', 200);
      }),
    );

    await api.createAssignment(
      projectId: 8,
      formId: 5,
      enumeratorId: 42,
      targetCount: 30,
    );
  });

  test(
    'questionnaire creation posts a project-scoped versioned schema',
    () async {
      final api = CmrgApi(
        baseUri: Uri.parse('https://cmrg.example/api/'),
        tokenStore: MemoryTokenStore('session-token'),
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/forms');
          expect(request.headers['authorization'], 'Bearer session-token');
          expect(jsonDecode(request.body), {
            'title': 'Community Survey',
            'project_id': 8,
            'schema': {
              'fields': [
                {
                  'name': 'respondent_name',
                  'label': 'Respondent name',
                  'type': 'text',
                },
              ],
              'groups': [],
            },
          });
          return http.Response(
            jsonEncode({
              'id': 5,
              'title': 'Community Survey',
              'schema': {
                'fields': [
                  {
                    'name': 'respondent_name',
                    'label': 'Respondent name',
                    'type': 'text',
                  },
                ],
                'groups': [],
              },
              'base_version_id': null,
              'project_id': 8,
              'status': 'draft',
              'review_note': '',
              'created_by': 11,
              'published_version_id': null,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final questionnaire = await api.createQuestionnaire(
        projectId: 8,
        title: ' Community Survey ',
        schema: {
          'fields': [
            {
              'name': 'respondent_name',
              'label': 'Respondent name',
              'type': 'text',
            },
          ],
          'groups': <Map<String, dynamic>>[],
        },
      );

      expect(questionnaire.id, 5);
      expect(questionnaire.status, 'draft');
    },
  );

  test(
    'media upload sends an idempotency key and verifies its receipt',
    () async {
      final api = CmrgApi(
        baseUri: Uri.parse('https://cmrg.example/api/'),
        tokenStore: MemoryTokenStore('session-token'),
        client: MockClient((request) async {
          expect(request, isA<http.Request>());
          expect(request.method, 'POST');
          expect(request.url.path, '/api/media');
          expect(request.headers['authorization'], 'Bearer session-token');
          expect(
            request.headers['content-type'],
            startsWith('multipart/form-data; boundary='),
          );
          expect(request.body, contains('name="upload_key"'));
          expect(request.body, contains('offline-audio-1'));
          expect(request.body, contains('filename="interview.wav"'));
          expect(request.body, contains('content-type: audio/wav'));
          expect(_containsBytes(request.bodyBytes, [1, 2, 3]), isTrue);
          return http.Response(
            jsonEncode({
              'id': 87,
              'submission_id': null,
              'name': 'interview.wav',
              'content_type': 'audio/wav',
              'size_bytes': 3,
              'sha256': '039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a1a2011cfb81',
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final receipt = await api.uploadMedia(
        uploadKey: 'offline-audio-1',
        fileName: 'interview.wav',
        contentType: 'audio/wav',
        bytes: [1, 2, 3],
      );

      expect(receipt.id, 87);
      expect(receipt.sizeBytes, 3);
      expect(
        receipt.sha256,
        '039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a1a2011cfb81',
      );
    },
  );

  test(
    'media upload rejects a receipt with mismatched integrity metadata',
    () async {
      final api = CmrgApi(
        baseUri: Uri.parse('https://cmrg.example/api/'),
        tokenStore: MemoryTokenStore('session-token'),
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'id': 87,
              'name': 'interview.wav',
              'content_type': 'audio/wav',
              'size_bytes': 2,
              'sha256': 'wrong',
            }),
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      await expectLater(
        api.uploadMedia(
          uploadKey: 'offline-audio-1',
          fileName: 'interview.wav',
          contentType: 'audio/wav',
          bytes: [1, 2, 3],
        ),
        throwsA(isA<ApiException>()),
      );
    },
  );

  test(
    'XLSForm import sends a bounded project-scoped multipart request',
    () async {
      final api = CmrgApi(
        baseUri: Uri.parse('https://cmrg.example/api/'),
        tokenStore: MemoryTokenStore('session-token'),
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/forms/import');
          expect(request.headers['authorization'], 'Bearer session-token');
          expect(
            request.headers['content-type'],
            startsWith('multipart/form-data; boundary='),
          );
          final body = request.body;
          expect(body, contains('name="project_id"'));
          expect(body, contains('name="file"; filename="survey.csv"'));
          expect(body, contains('type,name,label'));
          return http.Response(
            jsonEncode({
              'id': 5,
              'title': 'survey',
              'schema': {
                'fields': [
                  {
                    'name': 'respondent_name',
                    'label': 'Respondent name',
                    'type': 'text',
                  },
                ],
                'groups': [],
              },
              'base_version_id': null,
              'project_id': 8,
              'status': 'draft',
              'review_note': '',
              'created_by': 11,
              'published_version_id': null,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final questionnaire = await api.importQuestionnaire(
        projectId: 8,
        filename: 'survey.csv',
        bytes: utf8.encode(
          'type,name,label\ntext,respondent_name,Respondent name\n',
        ),
      );

      expect(questionnaire.id, 5);
      expect(questionnaire.title, 'survey');
      expect(questionnaire.status, 'draft');
    },
  );

  test(
    'questionnaire import rejects unsupported files before sending',
    () async {
      final api = CmrgApi(
        baseUri: Uri.parse('https://cmrg.example/api/'),
        tokenStore: MemoryTokenStore('session-token'),
        client: MockClient((_) async => http.Response('{}', 200)),
      );

      await expectLater(
        api.importQuestionnaire(
          projectId: 8,
          filename: 'survey.pdf',
          bytes: [1, 2, 3],
        ),
        throwsA(isA<ApiException>()),
      );
    },
  );

  test(
    'assigned questionnaire uses the existing immutable version endpoint',
    () async {
      final api = CmrgApi(
        baseUri: Uri.parse('https://cmrg.example/api/'),
        tokenStore: MemoryTokenStore('session-token'),
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/api/forms/5/versions/12');
          expect(request.headers['authorization'], 'Bearer session-token');
          return http.Response(
            jsonEncode({
              'id': 5,
              'title': 'Household Questionnaire',
              'schema': {
                'fields': [
                  {
                    'name': 'household_size',
                    'label': 'Household size',
                    'type': 'number',
                  },
                ],
                'groups': [],
              },
              'version_id': 12,
              'version_number': 2,
              'project_id': 3,
              'active': true,
              'geofence_enabled': false,
              'target_lat': null,
              'target_lon': null,
              'radius_m': null,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final form = await api.assignedQuestionnaire(5, 12);

      expect(form.id, 5);
      expect(form.versionId, 12);
      expect(form.versionNumber, 2);
      expect(form.schema['fields'], hasLength(1));
    },
  );

  test('assigned questionnaire rejects malformed schema response', () async {
    final api = CmrgApi(
      baseUri: Uri.parse('https://cmrg.example/api/'),
      tokenStore: MemoryTokenStore('session-token'),
      client: MockClient(
        (_) async => http.Response(
          '{"id":5,"title":"Broken","schema":{},"version_id":12,"version_number":2}',
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );

    await expectLater(
      api.assignedQuestionnaire(5, 12),
      throwsA(isA<ApiException>()),
    );
  });

  test(
    'questionnaire submission sends the pinned version and idempotency key',
    () async {
      final api = CmrgApi(
        baseUri: Uri.parse('https://cmrg.example/api/'),
        tokenStore: MemoryTokenStore('session-token'),
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/submissions');
          expect(request.headers['authorization'], 'Bearer session-token');
          expect(jsonDecode(request.body), {
            'form_id': 5,
            'form_version_id': 12,
            'assignment_id': 44,
            'instance_id': 'instance-123456',
            'answers': {'consent': 'yes'},
            'duration_seconds': 45,
            'device_started_at': '2026-11-18T11:59:00.000Z',
            'device_finished_at': '2026-11-18T12:00:00.000Z',
            'device_submitted_at': '2026-11-18T12:00:00.000Z',
            'elapsed_duration_seconds': 60,
            'active_duration_seconds': 45,
            'pause_count': 1,
            'timing_events': [
              {
                'event_id': '0123456789abcdef',
                'event_type': 'interview_paused',
                'occurred_at': '2026-11-18T11:59:20.000Z',
              },
            ],
            'latitude': 6.5244,
            'longitude': 3.3792,
            'gps_accuracy': 8.5,
            'gps_captured_at': '2026-11-18T12:00:00.000Z',
          });
          return http.Response(
            '{"id":91,"form_version_id":12}',
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final receipt = await api.submitQuestionnaire(
        formId: 5,
        versionId: 12,
        assignmentId: 44,
        instanceId: 'instance-123456',
        answers: {'consent': 'yes'},
        durationSeconds: 45,
        startedAt: DateTime.utc(2026, 11, 18, 11, 59),
        finishedAt: DateTime.utc(2026, 11, 18, 12),
        deviceSubmittedAt: DateTime.utc(2026, 11, 18, 12),
        elapsedDurationSeconds: 60,
        activeDurationSeconds: 45,
        pauseCount: 1,
        timingEvents: [
          InterviewTimingEvent(
            eventId: '0123456789abcdef',
            eventType: 'interview_paused',
            occurredAt: DateTime.utc(2026, 11, 18, 11, 59, 20),
          ),
        ],
        latitude: 6.5244,
        longitude: 3.3792,
        gpsAccuracy: 8.5,
        gpsCapturedAt: DateTime.utc(2026, 11, 18, 12),
      );

      expect(receipt['id'], 91);
    },
  );

  test('live location uses the shared idempotent API contract', () async {
    final sample = LocationSample(
      userId: 42,
      clientId: 'location-event-0001',
      latitude: 6.5244,
      longitude: 3.3792,
      accuracy: 8.5,
      capturedAt: DateTime.utc(2026, 11, 19, 8),
      assignmentId: 7,
    );
    final api = CmrgApi(
      baseUri: Uri.parse('https://cmrg.example/api/'),
      tokenStore: MemoryTokenStore('session-token'),
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/location');
        expect(request.headers['authorization'], 'Bearer session-token');
        expect(jsonDecode(request.body), sample.toApiJson());
        return http.Response('{"ok":true,"duplicate":false}', 200);
      }),
    );

    await api.sendLiveLocation(sample);
  });

  test('offline location batch checks the full idempotent receipt', () async {
    final samples = [
      LocationSample(
        userId: 42,
        clientId: 'offline-location-001',
        latitude: 6.5,
        longitude: 3.4,
        accuracy: 12,
        capturedAt: DateTime.utc(2026, 11, 19, 7),
      ),
      LocationSample(
        userId: 42,
        clientId: 'offline-location-002',
        latitude: 6.51,
        longitude: 3.41,
        accuracy: 9,
        capturedAt: DateTime.utc(2026, 11, 19, 7, 1),
      ),
    ];
    final api = CmrgApi(
      baseUri: Uri.parse('https://cmrg.example/api/'),
      tokenStore: MemoryTokenStore('session-token'),
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/location/sync');
        expect(request.headers['authorization'], 'Bearer session-token');
        expect(jsonDecode(request.body), {
          'points': samples.map((sample) => sample.toApiJson()).toList(),
        });
        return http.Response(
          '{"ok":true,"tracking_enabled":true,"accepted":1,"duplicates":1}',
          200,
        );
      }),
    );

    final receipt = await api.syncLocationHistory(samples);

    expect(receipt.accepted, 1);
    expect(receipt.duplicates, 1);
  });

  test(
    'paused location sync is surfaced instead of clearing its queue',
    () async {
      final api = CmrgApi(
        baseUri: Uri.parse('https://cmrg.example/api/'),
        tokenStore: MemoryTokenStore('session-token'),
        client: MockClient(
          (_) async => http.Response(
            '{"ok":false,"tracking_enabled":false,"accepted":0,"duplicates":0,"message":"Location sharing is paused"}',
            200,
          ),
        ),
      );

      await expectLater(
        api.syncLocationHistory([
          LocationSample(
            userId: 42,
            clientId: 'offline-location-001',
            latitude: 6.5,
            longitude: 3.4,
            capturedAt: DateTime.utc(2026, 11, 19, 7),
          ),
        ]),
        throwsA(isA<ApiException>()),
      );
    },
  );

  test('an unauthorized stored session is cleared', () async {
    final tokenStore = MemoryTokenStore('expired-token');
    final api = CmrgApi(
      baseUri: Uri.parse('https://cmrg.example/api/'),
      tokenStore: tokenStore,
      client: MockClient(
        (_) async => http.Response('{"detail":"Invalid session"}', 401),
      ),
    );

    await expectLater(api.restoreSession(), throwsA(isA<ApiException>()));
    expect(tokenStore.token, isNull);
  });

  test(
    'a connection failure does not erase a possibly valid session',
    () async {
      final tokenStore = MemoryTokenStore('session-token');
      final api = CmrgApi(
        baseUri: Uri.parse('https://cmrg.example/api/'),
        tokenStore: tokenStore,
        client: MockClient(
          (_) async => throw http.ClientException('Network unavailable'),
        ),
      );

      await expectLater(
        api.restoreSession(),
        throwsA(
          isA<ApiException>().having(
            (error) => error.isConnectivityFailure,
            'isConnectivityFailure',
            isTrue,
          ),
        ),
      );
      expect(tokenStore.token, 'session-token');
    },
  );
}
