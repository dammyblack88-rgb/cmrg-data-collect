import 'dart:convert';

import 'package:cmrg_data_collect/app.dart';
import 'package:cmrg_data_collect/data/cmrg_api.dart';
import 'package:cmrg_data_collect/data/interview_draft_store.dart';
import 'package:cmrg_data_collect/data/models.dart';
import 'package:cmrg_data_collect/data/offline_collection_store.dart';
import 'package:cmrg_data_collect/data/offline_session_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this.token]);

  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String value) async => token = value;

  @override
  Future<void> clear() async => token = null;
}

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

class MemoryOfflineCollectionStore implements OfflineCollectionStore {
  final Map<int, List<Assignment>> assignments = {};
  final Map<String, QuestionnaireVersion> questionnaires = {};

  String _questionnaireKey(
    int userId,
    int assignmentId,
    int formId,
    int versionId,
  ) => '$userId:$assignmentId:$formId:$versionId';

  @override
  Future<List<Assignment>?> readAssignments(int userId) async =>
      assignments[userId];

  @override
  Future<void> writeAssignments(int userId, List<Assignment> value) async {
    assignments[userId] = value;
  }

  @override
  Future<void> deleteAssignments(int userId) async {
    assignments.remove(userId);
  }

  @override
  Future<QuestionnaireVersion?> readQuestionnaire({
    required int userId,
    required int assignmentId,
    required int formId,
    required int versionId,
  }) async =>
      questionnaires[_questionnaireKey(
        userId,
        assignmentId,
        formId,
        versionId,
      )];

  @override
  Future<void> writeQuestionnaire({
    required int userId,
    required int assignmentId,
    required QuestionnaireVersion questionnaire,
  }) async {
    questionnaires[_questionnaireKey(
          userId,
          assignmentId,
          questionnaire.id,
          questionnaire.versionId,
        )] =
        questionnaire;
  }

  @override
  Future<void> deleteQuestionnaire({
    required int userId,
    required int assignmentId,
    required int formId,
    required int versionId,
  }) async {
    questionnaires.remove(
      _questionnaireKey(userId, assignmentId, formId, versionId),
    );
  }
}

class MemoryOfflineSessionStore implements OfflineSessionStore {
  MemoryOfflineSessionStore(this.user);

  UserProfile? user;

  @override
  Future<UserProfile?> readLast() async => user;

  @override
  Future<void> cache(UserProfile value) async => user = value;

  @override
  Future<void> clearLast() async => user = null;
}

Map<String, dynamic> userJson() => {
  'id': 42,
  'name': 'Field Enumerator',
  'email': 'field@example.org',
  'role': 'enumerator',
  'department': 'Field Operations',
  'organization': {'name': 'CMRG'},
};

void useTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets(
    'project questionnaire studio preserves manually reordered questions',
    (tester) async {
      Map<String, dynamic>? createBody;
      Map<String, dynamic>? assignmentBody;
      var questionnaireCreated = false;
      var assignmentCreated = false;
      final client = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/api/projects') {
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
              'total': 1,
              'offset': 0,
              'limit': 50,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'GET' &&
            request.url.path == '/api/projects/8/forms') {
          return http.Response(
            jsonEncode([
              {
                'id': 5,
                'title': 'Published Community Survey',
                'schema': {
                  'fields': [
                    {
                      'name': 'respondent_name',
                      'label': 'Respondent name',
                      'type': 'text',
                      'required': true,
                    },
                  ],
                  'groups': [],
                },
                'version_id': 12,
                'version_number': 1,
                'project_id': 8,
                'active': true,
                'geofence_enabled': false,
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'GET' &&
            request.url.path == '/api/questionnaire-drafts') {
          return http.Response(
            jsonEncode(
              questionnaireCreated
                  ? [
                      {
                        'id': 6,
                        'title': 'Community Survey',
                        'schema': {'fields': [], 'groups': []},
                        'project_id': 8,
                        'base_version_id': null,
                        'status': 'draft',
                        'review_note': '',
                        'created_by': 11,
                        'published_version_id': null,
                      },
                    ]
                  : [],
            ),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'GET' &&
            request.url.path == '/api/projects/8/enumerators') {
          return http.Response(
            '[{"id":42,"name":"Field Enumerator","email":"field@example.org"}]',
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'GET' && request.url.path == '/api/assignments') {
          return http.Response(
            jsonEncode(
              assignmentCreated
                  ? [
                      {
                        'id': 91,
                        'project_id': 8,
                        'form_id': 5,
                        'form_version_id': 12,
                        'enumerator_id': 42,
                        'status': 'active',
                        'target_count': 30,
                        'instructions': '',
                        'instructions_acknowledged_at': null,
                        'project_name': 'Community Pilot',
                        'form_title': 'Community Survey',
                        'enumerator_name': 'Field Enumerator',
                        'form_version_number': 1,
                      },
                    ]
                  : [],
            ),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'POST' && request.url.path == '/api/forms') {
          createBody = jsonDecode(request.body) as Map<String, dynamic>;
          questionnaireCreated = true;
          return http.Response(
            jsonEncode({
              'id': 6,
              'title': 'Community Survey',
              'schema': {
                'fields': [
                  {
                    'name': 'respondent_name',
                    'label': 'Respondent name',
                    'type': 'text',
                    'required': true,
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
        }
        if (request.method == 'POST' &&
            request.url.path == '/api/projects/8/assignments') {
          assignmentBody = jsonDecode(request.body) as Map<String, dynamic>;
          assignmentCreated = true;
          return http.Response('{"id":91}', 200);
        }
        throw StateError(
          'Unexpected request: ${request.method} ${request.url}',
        );
      });
      const user = UserProfile(
        id: 11,
        name: 'Research Manager',
        email: 'manager@example.org',
        role: 'research_manager',
        department: 'Research and Project Management',
        organizationName: 'CMRG',
      );

      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: ProjectsScreen(
            api: CmrgApi(
              baseUri: Uri.parse('https://cmrg.example/api/'),
              tokenStore: MemoryTokenStore('session-token'),
              client: client,
            ),
            user: user,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('project-questionnaires-8')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('questionnaire-create')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('questionnaire-title')),
        'Community Survey',
      );
      await tester.enterText(
        find.byKey(const Key('questionnaire-default-language')),
        'French',
      );
      await tester.enterText(
        find.byKey(const Key('section-add-label')),
        'Respondent profile',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('section-add')));
      await tester.pumpAndSettle();
      Future<void> revealInQuestionList(
        Finder target, {
        bool fromStart = false,
      }) async {
        if (fromStart) {
          await tester.drag(
            find.byKey(const Key('question-list')),
            const Offset(0, 3000),
          );
          await tester.pumpAndSettle();
        }
        for (
          var attempt = 0;
          target.evaluate().isEmpty && attempt < 30;
          attempt++
        ) {
          await tester.drag(
            find.byKey(const Key('question-list')),
            const Offset(0, -300),
          );
          await tester.pumpAndSettle();
        }
        expect(target, findsOneWidget);
        await tester.ensureVisible(target);
      }

      await revealInQuestionList(find.byKey(const Key('question-label-1')));
      await tester.enterText(
        find.byKey(const Key('question-label-1')),
        'Respondent name',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await revealInQuestionList(
        find.byKey(const Key('question-section-1-section_0')),
      );
      tester
          .widget<ChoiceChip>(
            find.byKey(const Key('question-section-1-section_0')),
          )
          .onSelected!
          .call(true);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('question-add')));
      await tester.tap(find.byKey(const Key('question-add')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('question-list')), findsOneWidget);
      expect(find.byType(Scrollable), findsWidgets);
      await revealInQuestionList(find.byKey(const Key('question-label-2')));
      expect(find.text('Question 2'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('question-label-2')),
        'Respondent location',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      tester
          .widget<DropdownButtonFormField<String>>(
            find.byKey(const Key('question-type-2')),
          )
          .onChanged!
          .call('gps');
      await tester.pumpAndSettle();
      await revealInQuestionList(
        find.byKey(const Key('question-section-2-section_0')),
      );
      tester
          .widget<ChoiceChip>(
            find.byKey(const Key('question-section-2-section_0')),
          )
          .onSelected!
          .call(true);
      await tester.pumpAndSettle();
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<IconButton>(find.byKey(const Key('question-move-up-2')))
            .onPressed,
        isNotNull,
      );
      tester
          .widget<IconButton>(find.byKey(const Key('question-move-up-2')))
          .onPressed!
          .call();
      await tester.pumpAndSettle();
      await revealInQuestionList(
        find.byKey(const Key('section-type-section_0')),
        fromStart: true,
      );
      tester
          .widget<DropdownButtonFormField<String>>(
            find.byKey(const Key('section-type-section_0')),
          )
          .onChanged!
          .call('group');
      await tester.pumpAndSettle();
      await revealInQuestionList(
        find.byKey(const Key('section-add-label')),
        fromStart: true,
      );
      await tester.enterText(
        find.byKey(const Key('section-add-label')),
        'Household members',
      );
      tester.testTextInput.hide();
      await tester.tap(find.byKey(const Key('section-add')));
      await tester.pumpAndSettle();
      await revealInQuestionList(
        find.byKey(const Key('section-parent-section_1')),
      );
      tester
          .widget<DropdownButtonFormField<String>>(
            find.byKey(const Key('section-parent-section_1')),
          )
          .onChanged!
          .call('section_0');
      tester
          .widget<DropdownButtonFormField<String>>(
            find.byKey(const Key('section-type-section_1')),
          )
          .onChanged!
          .call('repeat');
      await tester.pumpAndSettle();
      await revealInQuestionList(
        find.byKey(const Key('section-repeat-count-section_1')),
      );
      await tester.enterText(
        find.byKey(const Key('section-repeat-count-section_1')),
        '2',
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const Key('section-repeat-count-section_1')),
            )
            .controller!
            .text,
        '2',
      );
      await revealInQuestionList(
        find.byKey(const Key('section-translations-section_0')),
        fromStart: true,
      );
      await tester.enterText(
        find.byKey(const Key('section-translations-section_0')),
        'French | Profil du répondant',
      );
      final repeatCountValidator = tester
          .widget<TextFormField>(
            find.byKey(const Key('section-repeat-count-section_1')),
          )
          .validator!;
      expect(repeatCountValidator('0'), isNull);
      expect(repeatCountValidator('100'), isNull);
      expect(repeatCountValidator('-1'), isNotNull);
      expect(repeatCountValidator('101'), isNotNull);
      expect(repeatCountValidator('1000'), isNotNull);
      expect(repeatCountValidator('2.5'), isNotNull);
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await revealInQuestionList(
        find.byKey(const Key('question-section-2-section_1')),
      );
      tester
          .widget<ChoiceChip>(
            find.byKey(const Key('question-section-1-section_1')),
          )
          .onSelected!
          .call(true);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('question-add')));
      await tester.tap(find.byKey(const Key('question-add')));
      await tester.pumpAndSettle();
      await revealInQuestionList(find.byKey(const Key('question-label-3')));
      await tester.enterText(
        find.byKey(const Key('question-label-3')),
        'Preferred language',
      );
      tester.testTextInput.hide();
      tester
          .widget<DropdownButtonFormField<String>>(
            find.byKey(const Key('question-type-3')),
          )
          .onChanged!
          .call('select');
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('question-choices-3')),
        'English | en\nYoruba | yo',
      );
      await tester.enterText(
        find.byKey(const Key('question-choice-translations-3')),
        'en | French | Anglais\nyo | French | Yoruba',
      );
      await revealInQuestionList(
        find.byKey(const Key('question-section-3-section_1')),
      );
      tester
          .widget<ChoiceChip>(
            find.byKey(const Key('question-section-3-section_1')),
          )
          .onSelected!
          .call(true);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('questionnaire-create-submit')));
      await tester.pumpAndSettle();

      expect(createBody?['project_id'], 8);
      expect(createBody?['title'], 'Community Survey');
      expect(
        (createBody?['schema'] as Map<String, dynamic>)['schema_version'],
        1,
      );
      final schema = createBody?['schema'] as Map<String, dynamic>;
      expect(schema['fields'], isEmpty);
      expect(schema['default_language'], 'French');
      expect(schema['groups'], [
        {
          'name': 'respondent_profile',
          'label': 'Respondent profile',
          'label_translations': {'French': 'Profil du répondant'},
          'type': 'group',
          'fields': [
            {
              'name': 'respondent_name',
              'label': 'Respondent name',
              'type': 'text',
              'required': true,
              'source_order': 1,
            },
          ],
          'groups': [
            {
              'name': 'household_members',
              'label': 'Household members',
              'type': 'repeat',
              'repeat_count': 2,
              'fields': [
                {
                  'name': 'respondent_location',
                  'label': 'Respondent location',
                  'type': 'gps',
                  'required': true,
                  'source_order': 0,
                },
                {
                  'name': 'preferred_language',
                  'label': 'Preferred language',
                  'type': 'select',
                  'required': true,
                  'choices': [
                    {
                      'label': 'English',
                      'value': 'en',
                      'label_translations': {'French': 'Anglais'},
                    },
                    {
                      'label': 'Yoruba',
                      'value': 'yo',
                      'label_translations': {'French': 'Yoruba'},
                    },
                  ],
                  'source_order': 1,
                },
              ],
              'groups': <Map<String, dynamic>>[],
              'source_order': 0,
            },
          ],
          'source_order': 0,
        },
      ]);
      await tester.tap(find.byKey(const Key('assign-questionnaire-5')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('assignment-enumerator')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Field Enumerator · field@example.org').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('assignment-target')), '30');
      await tester.tap(find.byKey(const Key('assignment-create-submit')));
      await tester.pumpAndSettle();

      expect(assignmentBody, {
        'form_id': 5,
        'enumerator_id': 42,
        'target_count': 30,
        'due_at': null,
      });
      expect(
        find.text('Field Enumerator · active · target 30'),
        findsOneWidget,
      );
    },
  );

  testWidgets('project managers can create a project using the CMRG API', (
    tester,
  ) async {
    final tokenStore = MemoryTokenStore('session-token');
    var projectsCreated = false;
    Map<String, dynamic>? createBody;
    final client = MockClient((request) async {
      if (request.url.path == '/api/projects' && request.method == 'GET') {
        final items = projectsCreated
            ? [
                {
                  'id': 8,
                  'project_code': 'PILOT_8',
                  'name': 'Community Pilot',
                  'description': 'North zone',
                  'status': 'draft',
                  'created_at': '2026-11-18T10:00:00+00:00',
                  'client_name': 'Coastal Foods',
                  'client_organization': 'Coastal Research',
                  'client_contact': 'research@example.org',
                  'objectives': 'Measure awareness.',
                  'start_date': '2026-11-20',
                  'end_date': '2026-12-20',
                },
              ]
            : <Map<String, dynamic>>[];
        return http.Response(
          jsonEncode({
            'items': items,
            'total': items.length,
            'offset': 0,
            'limit': 50,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/api/projects' && request.method == 'POST') {
        createBody = jsonDecode(request.body) as Map<String, dynamic>;
        projectsCreated = true;
        return http.Response(
          jsonEncode({
            'id': 8,
            'project_code': 'PILOT_8',
            'name': 'Community Pilot',
            'description': 'North zone',
            'status': 'draft',
            'created_at': '2026-11-18T10:00:00+00:00',
            'client_name': 'Coastal Foods',
            'client_organization': 'Coastal Research',
            'client_contact': 'research@example.org',
            'objectives': 'Measure awareness.',
            'start_date': '2026-11-20',
            'end_date': '2026-12-20',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });
    const user = UserProfile(
      id: 11,
      name: 'Research Manager',
      email: 'manager@example.org',
      role: 'research_manager',
      department: 'Research and Project Management',
      organizationName: 'CMRG',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ProjectsScreen(
          api: CmrgApi(
            baseUri: Uri.parse('https://cmrg.example/api/'),
            tokenStore: tokenStore,
            client: client,
          ),
          user: user,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('No research projects are available in this workspace.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('project-create')));
    await tester.pumpAndSettle();
    final generatedCode = tester
        .widget<TextFormField>(find.byKey(const Key('project-code')))
        .controller!
        .text;
    expect(generatedCode, matches(RegExp(r'^CMRG-[A-Z]{4}-\d{4}$')));
    await tester.enterText(
      find.byKey(const Key('project-name')),
      'Community Pilot',
    );
    await tester.enterText(find.byKey(const Key('project-code')), 'PILOT_8');
    await tester.enterText(
      find.byKey(const Key('project-description')),
      'North zone',
    );
    await tester.enterText(
      find.byKey(const Key('project-client-name')),
      'Coastal Foods',
    );
    await tester.enterText(
      find.byKey(const Key('project-client-organization')),
      'Coastal Research',
    );
    await tester.enterText(
      find.byKey(const Key('project-client-contact')),
      'research@example.org',
    );
    await tester.enterText(
      find.byKey(const Key('project-objectives')),
      'Measure awareness.',
    );
    await tester.enterText(
      find.byKey(const Key('project-start-date')),
      '2026-11-20',
    );
    await tester.enterText(
      find.byKey(const Key('project-end-date')),
      '2026-12-20',
    );
    await tester.tap(find.byKey(const Key('project-create-submit')));
    await tester.pumpAndSettle();

    expect(createBody, {
      'name': 'Community Pilot',
      'description': 'North zone',
      'project_code': 'PILOT_8',
      'client_name': 'Coastal Foods',
      'client_organization': 'Coastal Research',
      'client_contact': 'research@example.org',
      'objectives': 'Measure awareness.',
      'start_date': '2026-11-20',
      'end_date': '2026-12-20',
    });
    expect(find.text('Community Pilot'), findsOneWidget);
    expect(find.text('PILOT_8'), findsOneWidget);
    expect(find.text('Situation Room project access code'), findsOneWidget);
    expect(
      find.text('Client: Coastal Foods · Coastal Research'),
      findsOneWidget,
    );
  });

  testWidgets(
    'sign in stores the token without fetching assignments at startup',
    (tester) async {
      final tokenStore = MemoryTokenStore();
      http.Request? loginRequest;
      final client = MockClient((request) async {
        if (request.url.path == '/api/auth/login') {
          loginRequest = request;
          return http.Response(
            jsonEncode({'token': 'server-session-token', 'user': userJson()}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path == '/api/assignments') {
          expect(
            request.headers['authorization'],
            'Bearer server-session-token',
          );
          return http.Response(
            '[]',
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        throw StateError(
          'Unexpected request: ${request.method} ${request.url}',
        );
      });
      final api = CmrgApi(
        baseUri: Uri.parse('https://cmrg.example/api/'),
        tokenStore: tokenStore,
        client: client,
      );

      await tester.pumpWidget(CmrgDataCollectApp(api: api));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('auth-email')),
        'field@example.org',
      );
      await tester.enterText(
        find.byKey(const Key('auth-password')),
        'FieldPassword123!',
      );
      await tester.ensureVisible(find.byKey(const Key('auth-submit')));
      await tester.tap(find.byKey(const Key('auth-submit')));
      await tester.pumpAndSettle();

      expect(loginRequest, isNotNull);
      expect(jsonDecode(loginRequest!.body)['remember_device'], isFalse);
      expect(tokenStore.token, 'server-session-token');
      expect(
        find.text(
          'No assigned forms are saved on this device yet. Tap Refresh assignments when online to load your work.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Refresh assignments'));
      await tester.pumpAndSettle();
      expect(
        find.text('No assignments are available for this account yet.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'restores a previously verified profile when the server is unreachable',
    (tester) async {
      useTallViewport(tester);
      const cachedUser = UserProfile(
        id: 42,
        name: 'Research Manager',
        email: 'manager@example.org',
        role: 'org_admin',
        department: 'Research and Project Management',
        organizationName: 'CMRG',
        organizationId: 7,
      );
      final api = CmrgApi(
        baseUri: Uri.parse('https://cmrg.example/api/'),
        tokenStore: MemoryTokenStore('saved-session-token'),
        client: MockClient(
          (request) async =>
              throw http.ClientException('Network unavailable', request.url),
        ),
      );

      await tester.pumpWidget(
        CmrgDataCollectApp(
          api: api,
          offlineSessionStore: MemoryOfflineSessionStore(cachedUser),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Field assignments'), findsOneWidget);
      expect(
        find.textContaining(
          'Offline mode: using the last saved session and assigned work.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'enumerator registration waits for admin approval without email verification',
    (tester) async {
      useTallViewport(tester);
      final tokenStore = MemoryTokenStore();
      Map<String, dynamic>? requestBody;
      final client = MockClient((request) async {
        if (request.url.path == '/api/auth/register') {
          requestBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'status': 'pending_review',
              'message':
                  'Your request is waiting for workspace administrator approval.',
            }),
            202,
            headers: {'content-type': 'application/json'},
          );
        }
        throw StateError(
          'Unexpected request: ${request.method} ${request.url}',
        );
      });
      final api = CmrgApi(
        baseUri: Uri.parse('https://cmrg.example/api/'),
        tokenStore: tokenStore,
        client: client,
      );

      await tester.pumpWidget(CmrgDataCollectApp(api: api));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Need an account? Request access'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('access-name')),
        'Field Enumerator',
      );
      await tester.enterText(
        find.byKey(const Key('auth-email')),
        'field@example.org',
      );
      await tester.enterText(
        find.byKey(const Key('workspace-slug')),
        'cmrg',
      );
      await tester.enterText(
        find.byKey(const Key('auth-password')),
        'FieldPassword123!',
      );
      await tester.enterText(
        find.byKey(const Key('access-confirm-password')),
        'FieldPassword123!',
      );
      await tester.ensureVisible(find.byKey(const Key('auth-submit')));
      await tester.tap(find.byKey(const Key('auth-submit')));
      await tester.pumpAndSettle();

      expect(requestBody?['role'], 'enumerator');
      expect(requestBody?['organization_slug'], 'cmrg');
      expect(requestBody?['email'], 'field@example.org');
      expect(requestBody?['invite_code'], '');
      expect(tokenStore.token, isNull);
      expect(find.textContaining('administrator approval'), findsOneWidget);
    },
  );

  testWidgets('enumerator can submit a questionnaire with grouped sections', (
    tester,
  ) async {
    useTallViewport(tester);
    final tokenStore = MemoryTokenStore('session-token');
    var acknowledged = false;
    var assignmentReads = 0;
    Map<String, dynamic>? submitted;
    final client = MockClient((request) async {
      if (request.url.path == '/api/assignments' && request.method == 'GET') {
        assignmentReads++;
        expect(request.headers['authorization'], 'Bearer session-token');
        final assignment = {
          'id': 9,
          'project_id': 3,
          'form_id': 5,
          'form_version_id': 12,
          'form_version_number': 2,
          'enumerator_id': 42,
          'status': 'active',
          'target_count': 20,
          'instructions': 'Visit the selected community before noon.',
          'instructions_acknowledged_at': acknowledged
              ? '2026-03-01T10:00:00+00:00'
              : null,
          'project_name': 'Community Survey',
          'form_title': 'Household Questionnaire',
          'enumerator_name': 'Field Enumerator',
        };
        return http.Response(
          jsonEncode([assignment]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/api/assignments/9/acknowledge' &&
          request.method == 'POST') {
        acknowledged = true;
        return http.Response(
          jsonEncode({
            'id': 9,
            'instructions_acknowledged_at': '2026-03-01T10:00:00+00:00',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/api/forms/5/versions/12' &&
          request.method == 'GET') {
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
                  'source_order': 6,
                  'hint': 'Count all usual residents.',
                  'choices': [],
                },
              ],
              'groups': [
                {
                  'name': 'consent_group',
                  'label': 'Consent section',
                  'type': 'group',
                  'source_order': 0,
                  'fields': [],
                  'groups': [
                    {
                      'name': 'consent_details',
                      'label': 'Consent details',
                      'type': 'group',
                      'fields': [
                        {
                          'name': 'consent',
                          'label': 'Do you agree?',
                          'type': 'select',
                          'required': true,
                          'choices': [
                            {'value': 'yes', 'label': 'Yes'},
                            {'value': 'no', 'label': 'No'},
                          ],
                        },
                      ],
                      'groups': [],
                    },
                  ],
                },
              ],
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
      }
      if (request.url.path == '/api/submissions' && request.method == 'POST') {
        submitted = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          '{"id":91,"form_version_id":12}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });
    final api = CmrgApi(
      baseUri: Uri.parse('https://cmrg.example/api/'),
      tokenStore: tokenStore,
      client: client,
    );
    const user = UserProfile(
      id: 42,
      name: 'Field Enumerator',
      email: 'field@example.org',
      role: 'enumerator',
      department: 'Field Operations',
      organizationName: 'CMRG',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AssignmentsScreen(api: api, user: user, onLogout: () async {}),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Refresh assignments'));
    await tester.pumpAndSettle();
    expect(
      find.text('Visit the selected community before noon.'),
      findsOneWidget,
    );
    expect(find.text('Acknowledge instructions'), findsOneWidget);

    await tester.tap(find.text('Acknowledge instructions'));
    await tester.pumpAndSettle();

    expect(acknowledged, isTrue);
    expect(assignmentReads, 2);
    expect(find.textContaining('Acknowledged'), findsOneWidget);

    await tester.tap(find.byKey(const Key('open-questionnaire-9')));
    await tester.pumpAndSettle();
    expect(find.text('Household Questionnaire'), findsOneWidget);
    expect(find.text('Household size'), findsOneWidget);
    expect(find.text('Consent section'), findsOneWidget);
    expect(find.text('Consent details'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Consent section')).dy,
      lessThan(tester.getTopLeft(find.text('Household size')).dy),
    );
    expect(find.text('Do you agree? *'), findsOneWidget);
    expect(
      find.text(
        'This questionnaire uses features not supported by this Flutter build. It is shown as a read-only preview; do not use it for interviews.',
      ),
      findsNothing,
    );
    await tester.enterText(
      find.byKey(const Key('question-household_size')),
      '4',
    );
    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('questionnaire-submit')));
    await tester.pumpAndSettle();
    expect(submitted?['answers'], {'household_size': '4', 'consent': 'yes'});
  });

  testWidgets('repeat groups support fixed rows and submit row maps', (
    tester,
  ) async {
    useTallViewport(tester);
    Map<String, dynamic>? submitted;
    final client = MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.path == '/api/forms/5/versions/12') {
        return http.Response(
          jsonEncode({
            'id': 5,
            'title': 'Household Roster',
            'schema': {
              'fields': [],
              'groups': [
                {
                  'name': 'members',
                  'label': 'Household members',
                  'type': 'repeat',
                  'repeat_count': '1',
                  'fields': [
                    {
                      'name': 'member_age',
                      'label': 'Member age',
                      'type': 'number',
                    },
                  ],
                  'groups': [],
                },
              ],
            },
            'version_id': 12,
            'version_number': 1,
            'geofence_enabled': false,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.method == 'POST' && request.url.path == '/api/submissions') {
        submitted = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          '{"id":93,"form_version_id":12}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(
      MaterialApp(
        home: QuestionnairePreviewScreen(
          api: CmrgApi(
            baseUri: Uri.parse('https://cmrg.example/api/'),
            tokenStore: MemoryTokenStore('session-token'),
            client: client,
          ),
          formId: 5,
          versionId: 12,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Household members'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('question-members[0]:member_age')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('add-repeat-members')), findsOneWidget);
    expect(find.byKey(const Key('questionnaire-submit')), findsOneWidget);

    await tester.tap(find.byKey(const Key('add-repeat-members')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('question-members[1]:member_age')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('question-members[0]:adult_detail')),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('remove-repeat-members-1')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('question-members[1]:member_age')),
      findsNothing,
    );
    await tester.tap(find.byKey(const Key('add-repeat-members')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('question-members[0]:member_age')),
      '25',
    );
    await tester.enterText(
      find.byKey(const ValueKey('question-members[1]:member_age')),
      '31',
    );
    await tester.ensureVisible(find.byKey(const Key('questionnaire-submit')));
    await tester.tap(find.byKey(const Key('questionnaire-submit')));
    await tester.pumpAndSettle();

    expect(submitted?['answers'], {
      'members': [
        {'member_age': '25'},
        {'member_age': '31'},
      ],
    });
  });

  testWidgets(
    'dynamic nested repeats run expressions, relevance, constraints, and choice filters',
    (tester) async {
      useTallViewport(tester);
      tester.view.physicalSize = const Size(800, 1800);
      Map<String, dynamic>? submitted;
      final client = MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path == '/api/forms/5/versions/12') {
          return http.Response(
            jsonEncode({
              'id': 5,
              'title': 'Dynamic roster',
              'schema': {
                'fields': [
                  {
                    'name': 'household_size',
                    'label': 'Household size',
                    'type': 'number',
                    'required': true,
                    'source_order': 0,
                  },
                  {
                    'name': 'selected_region',
                    'label': 'Region',
                    'type': 'select',
                    'required': true,
                    'source_order': 1,
                    'choices': [
                      {'value': 'north', 'label': 'North'},
                      {'value': 'south', 'label': 'South'},
                    ],
                  },
                  {
                    'name': 'district',
                    'label': 'District',
                    'type': 'select',
                    'required': true,
                    'choice_filter': 'region = selected_region',
                    'source_order': 2,
                    'choices': [
                      {
                        'value': 'north-one',
                        'label': 'North One',
                        'region': 'north',
                      },
                      {
                        'value': 'south-one',
                        'label': 'South One',
                        'region': 'south',
                      },
                    ],
                  },
                ],
                'groups': [
                  {
                    'name': 'members',
                    'label': 'Members',
                    'type': 'repeat',
                    'repeat_count': r'${household_size}',
                    'source_order': 3,
                    'fields': [
                      {
                        'name': 'member_age',
                        'label': 'Age',
                        'type': 'number',
                        'required': true,
                        'constraint': '. >= 0',
                        'constraint_message': 'Age must be zero or more.',
                        'source_order': 0,
                      },
                      {
                        'name': 'member_double',
                        'label': 'Double age',
                        'type': 'calculated',
                        'calculation': r'${member_age} * 2',
                        'source_order': 1,
                      },
                      {
                        'name': 'adult_detail',
                        'label': 'Adult detail',
                        'type': 'text',
                        'relevant': r'${member_age} >= 18',
                        'required_expression': r'${member_age} >= 18',
                        'source_order': 2,
                      },
                    ],
                    'groups': [
                      {
                        'name': 'visit_section',
                        'label': 'Visit section',
                        'type': 'group',
                        'source_order': 3,
                        'fields': [],
                        'groups': [
                          {
                            'name': 'visits',
                            'label': 'Visits',
                            'type': 'repeat',
                            'repeat_count': 'position()',
                            'fields': [
                              {
                                'name': 'visit_comment',
                                'label': 'Visit comment',
                                'type': 'text',
                              },
                            ],
                            'groups': [],
                          },
                        ],
                      },
                    ],
                  },
                ],
              },
              'version_id': 12,
              'version_number': 1,
              'geofence_enabled': false,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'POST' &&
            request.url.path == '/api/submissions') {
          submitted = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            '{"id":94,"form_version_id":12}',
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        throw StateError(
          'Unexpected request: ${request.method} ${request.url}',
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          home: QuestionnairePreviewScreen(
            api: CmrgApi(
              baseUri: Uri.parse('https://cmrg.example/api/'),
              tokenStore: MemoryTokenStore('session-token'),
              client: client,
            ),
            formId: 5,
            versionId: 12,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('questionnaire-submit')), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('question-household_size')),
        '2',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('question-members[1]:member_age')),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const ValueKey('question-members[0].visits[0]:visit_comment'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const ValueKey('question-members[1].visits[1]:visit_comment'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('question-selected_region')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('North').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).last);
      await tester.pumpAndSettle();
      expect(find.text('North One'), findsOneWidget);
      expect(find.text('South One'), findsNothing);
      await tester.tap(find.text('North One').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('question-selected_region')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('South').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).last);
      await tester.pumpAndSettle();
      expect(find.text('North One'), findsNothing);
      expect(find.text('South One'), findsOneWidget);
      await tester.tap(find.text('South One').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('question-members[0]:member_age')),
      );
      await tester.enterText(
        find.byKey(const ValueKey('question-members[0]:member_age')),
        '-1',
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('question-members[1]:member_age')),
      );
      await tester.enterText(
        find.byKey(const ValueKey('question-members[1]:member_age')),
        '18',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('question-members[1]:adult_detail')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('question-members[0]:adult_detail')),
        findsNothing,
      );
      expect(find.text('36.0'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('questionnaire-submit')));
      await tester.tap(find.byKey(const Key('questionnaire-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Age must be zero or more.'), findsOneWidget);
      expect(find.text('Answer this question.'), findsOneWidget);
      expect(submitted, isNull);

      await tester.ensureVisible(
        find.byKey(const ValueKey('question-members[1]:adult_detail')),
      );
      await tester.enterText(
        find.byKey(const ValueKey('question-members[1]:adult_detail')),
        'verified',
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('question-members[0]:member_age')),
      );
      await tester.enterText(
        find.byKey(const ValueKey('question-members[0]:member_age')),
        '17',
      );
      await tester.ensureVisible(find.byKey(const Key('questionnaire-submit')));
      await tester.tap(find.byKey(const Key('questionnaire-submit')));
      await tester.pumpAndSettle();

      expect(submitted?['answers']['household_size'], '2');
      expect(submitted?['answers']['selected_region'], 'south');
      expect(submitted?['answers']['district'], 'south-one');
      final members = submitted?['answers']['members'] as List;
      expect(members, hasLength(2));
      expect(members[0]['member_age'], '17');
      expect(members[0]['member_double'], 34);
      expect(members[0]['visits'], hasLength(1));
      expect(members[1]['member_age'], '18');
      expect(members[1]['member_double'], 36);
      expect(members[1]['adult_detail'], 'verified');
      expect(members[1]['visits'], hasLength(2));
    },
  );

  testWidgets('mixed questionnaire nodes without source order stay read-only', (
    tester,
  ) async {
    useTallViewport(tester);
    final client = MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.path == '/api/forms/5/versions/12') {
        return http.Response(
          jsonEncode({
            'id': 5,
            'title': 'Unordered Questionnaire',
            'schema': {
              'fields': [
                {'name': 'first', 'label': 'First', 'type': 'text'},
              ],
              'groups': [
                {
                  'name': 'section',
                  'label': 'Section',
                  'type': 'group',
                  'fields': [
                    {'name': 'second', 'label': 'Second', 'type': 'text'},
                  ],
                  'groups': [],
                },
              ],
            },
            'version_id': 12,
            'version_number': 1,
            'geofence_enabled': false,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(
      MaterialApp(
        home: QuestionnairePreviewScreen(
          api: CmrgApi(
            baseUri: Uri.parse('https://cmrg.example/api/'),
            tokenStore: MemoryTokenStore('session-token'),
            client: client,
          ),
          formId: 5,
          versionId: 12,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('read-only preview'), findsOneWidget);
    expect(find.byKey(const Key('questionnaire-submit')), findsNothing);
  });

  testWidgets('unsupported XLSForm expressions remain read-only', (
    tester,
  ) async {
    useTallViewport(tester);
    final client = MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.path == '/api/forms/5/versions/12') {
        return http.Response(
          jsonEncode({
            'id': 5,
            'title': 'Unsupported expression',
            'schema': {
              'fields': [
                {
                  'name': 'external_value',
                  'label': 'External value',
                  'type': 'text',
                  'calculation': "pulldata('external', 'value')",
                },
              ],
              'groups': [],
            },
            'version_id': 12,
            'version_number': 1,
            'geofence_enabled': false,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(
      MaterialApp(
        home: QuestionnairePreviewScreen(
          api: CmrgApi(
            baseUri: Uri.parse('https://cmrg.example/api/'),
            tokenStore: MemoryTokenStore('session-token'),
            client: client,
          ),
          formId: 5,
          versionId: 12,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('read-only preview'), findsOneWidget);
    expect(find.text('Question type: text'), findsOneWidget);
    expect(find.byKey(const Key('questionnaire-submit')), findsNothing);
  });

  testWidgets('supported basic questionnaire validates and submits online', (
    tester,
  ) async {
    useTallViewport(tester);
    Map<String, dynamic>? submitted;
    final submissionAttempts = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.path == '/api/forms/5/versions/12') {
        return http.Response(
          jsonEncode({
            'id': 5,
            'title': 'Short Interview',
            'schema': {
              'fields': [
                {
                  'name': 'respondent_name',
                  'label': 'Respondent name',
                  'type': 'text',
                  'required': true,
                  'choices': [],
                },
                {
                  'name': 'interview_date',
                  'label': 'Interview date',
                  'type': 'date',
                  'required': true,
                },
              ],
              'groups': [],
            },
            'version_id': 12,
            'version_number': 2,
            'project_id': 3,
            'active': true,
            'geofence_enabled': false,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.method == 'POST' && request.url.path == '/api/submissions') {
        submitted = jsonDecode(request.body) as Map<String, dynamic>;
        submissionAttempts.add(submitted!);
        if (submissionAttempts.length == 1) {
          return http.Response(
            '{"detail":"Temporary server error"}',
            503,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          '{"id":91,"form_version_id":12}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(
      MaterialApp(
        home: QuestionnairePreviewScreen(
          api: CmrgApi(
            baseUri: Uri.parse('https://cmrg.example/api/'),
            tokenStore: MemoryTokenStore('session-token'),
            client: client,
          ),
          formId: 5,
          versionId: 12,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Online-only interview for basic forms. Answers are held in memory until submitted and will be lost if this screen closes. Offline draft persistence and media are not supported here. Supported repeat groups and XLSForm logic run locally; unsupported features remain read-only.',
      ),
      findsOneWidget,
    );

    await tester.dragUntilVisible(
      find.byKey(const Key('questionnaire-submit')),
      find.byType(Scrollable).last,
      const Offset(0, -250),
    );
    await tester.tap(find.byKey(const Key('questionnaire-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Answer this question.'), findsNWidgets(2));
    expect(submitted, isNull);

    await tester.enterText(
      find.byKey(const ValueKey('question-respondent_name')),
      'Ada Example',
    );
    await tester.tap(find.text('Select date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.byKey(const Key('questionnaire-submit')),
      find.byType(Scrollable).last,
      const Offset(0, -250),
    );
    await tester.tap(find.byKey(const Key('questionnaire-submit')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Temporary server error'), findsOneWidget);
    final firstInstanceId = submissionAttempts.single['instance_id'];
    await tester.dragUntilVisible(
      find.byKey(const Key('questionnaire-submit')),
      find.byType(Scrollable).last,
      const Offset(0, -250),
    );
    await tester.tap(find.byKey(const Key('questionnaire-submit')));
    await tester.pumpAndSettle();

    expect(submissionAttempts, hasLength(2));
    expect(submissionAttempts.last['instance_id'], firstInstanceId);
    expect(submitted?['form_id'], 5);
    expect(submitted?['form_version_id'], 12);
    expect(submitted?['answers'], {
      'respondent_name': 'Ada Example',
      'interview_date': matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')),
    });
    expect(submitted?['instance_id'], matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(submitted?['duration_seconds'], isA<int>());
    expect(find.text('Interview submitted. Receipt #91.'), findsOneWidget);
  });

  testWidgets('assigned interview restores and removes its saved draft', (
    tester,
  ) async {
    useTallViewport(tester);
    final draftStore = MemoryInterviewDraftStore();
    final key = InterviewDraftKey(
      userId: 42,
      assignmentId: 7,
      formId: 5,
      versionId: 12,
    );
    draftStore.drafts[key.storageKey] = InterviewDraft(
      formId: 5,
      versionId: 12,
      assignmentId: 7,
      instanceId: 'original-instance-id',
      startedAt: DateTime.utc(2026, 11, 18, 12),
      answers: {'respondent_name': 'Ada Example'},
    );
    Map<String, dynamic>? submitted;
    final submissionAttempts = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.path == '/api/forms/5/versions/12') {
        return http.Response(
          jsonEncode({
            'id': 5,
            'title': 'Short Interview',
            'schema': {
              'fields': [
                {
                  'name': 'respondent_name',
                  'label': 'Respondent name',
                  'type': 'text',
                  'required': true,
                },
              ],
              'groups': [],
            },
            'version_id': 12,
            'version_number': 2,
            'project_id': 3,
            'active': true,
            'geofence_enabled': false,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.method == 'POST' && request.url.path == '/api/submissions') {
        submitted = jsonDecode(request.body) as Map<String, dynamic>;
        submissionAttempts.add(submitted!);
        if (submissionAttempts.length == 1) {
          return http.Response(
            '{"detail":"Temporary server error"}',
            503,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          '{"id":92,"form_version_id":12}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(
      MaterialApp(
        home: QuestionnairePreviewScreen(
          api: CmrgApi(
            baseUri: Uri.parse('https://cmrg.example/api/'),
            tokenStore: MemoryTokenStore('session-token'),
            client: client,
          ),
          formId: 5,
          versionId: 12,
          assignmentId: 7,
          userId: 42,
          draftStore: draftStore,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'A saved draft for this assignment and questionnaire version was restored.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Recovered interviews remain paused until you resume them.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('resume-interview')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const ValueKey('question-respondent_name')),
          )
          .controller!
          .text,
      'Ada Example',
    );
    await tester.enterText(
      find.byKey(const ValueKey('question-respondent_name')),
      'Ada Example Updated',
    );
    await tester.pumpAndSettle();
    expect(
      draftStore.drafts[key.storageKey]!.answers['respondent_name'],
      'Ada Example Updated',
    );
    await tester.tap(find.byKey(const Key('interview-timing-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('questionnaire-submit')), findsNothing);
    expect(
      draftStore.drafts[key.storageKey]!.timingEvents.any(
        (event) => event.eventType == 'interview_paused',
      ),
      isTrue,
    );
    await tester.tap(find.byKey(const Key('resume-interview')));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.byKey(const Key('questionnaire-submit')),
      find.byType(Scrollable).last,
      const Offset(0, -250),
    );
    await tester.tap(find.byKey(const Key('questionnaire-submit')));
    await tester.pumpAndSettle();

    expect(draftStore.drafts, contains(key.storageKey));
    expect(find.textContaining('Temporary server error'), findsOneWidget);
    final originalInstanceId = submissionAttempts.first['instance_id'];
    await tester.dragUntilVisible(
      find.byKey(const Key('questionnaire-submit')),
      find.byType(Scrollable).last,
      const Offset(0, -250),
    );
    await tester.tap(find.byKey(const Key('questionnaire-submit')));
    await tester.pumpAndSettle();

    expect(submissionAttempts.last['instance_id'], originalInstanceId);
    expect(submitted?['instance_id'], 'original-instance-id');
    expect(submitted?['answers'], {'respondent_name': 'Ada Example Updated'});
    expect(draftStore.drafts, isEmpty);
    expect(find.text('Interview submitted. Receipt #92.'), findsOneWidget);
  });

  testWidgets(
    'enumerator can open a cached pinned form offline and retains failed submission as a draft',
    (tester) async {
      useTallViewport(tester);
      var online = true;
      final offlineStore = MemoryOfflineCollectionStore();
      final draftStore = MemoryInterviewDraftStore();
      final client = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/api/assignments') {
          if (!online) throw http.ClientException('network unavailable');
          return http.Response(
            jsonEncode([
              {
                'id': 7,
                'project_id': 3,
                'form_id': 5,
                'form_version_id': 12,
                'enumerator_id': 42,
                'status': 'active',
                'target_count': 20,
                'instructions': '',
                'instructions_acknowledged_at': null,
                'project_name': 'North zone',
                'form_title': 'Short Interview',
                'enumerator_name': 'Field Enumerator',
                'form_version_number': 2,
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'GET' &&
            request.url.path == '/api/forms/5/versions/12') {
          if (!online) throw http.ClientException('network unavailable');
          return http.Response(
            jsonEncode({
              'id': 5,
              'title': 'Short Interview',
              'schema': {
                'fields': [
                  {
                    'name': 'respondent_name',
                    'label': 'Respondent name',
                    'type': 'text',
                    'required': true,
                  },
                ],
                'groups': [],
              },
              'version_id': 12,
              'version_number': 2,
              'project_id': 3,
              'active': true,
              'geofence_enabled': false,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'POST' &&
            request.url.path == '/api/submissions') {
          throw http.ClientException('network unavailable');
        }
        throw StateError(
          'Unexpected request: ${request.method} ${request.url}',
        );
      });
      final api = CmrgApi(
        baseUri: Uri.parse('https://cmrg.example/api/'),
        tokenStore: MemoryTokenStore('session-token'),
        client: client,
      );
      const user = UserProfile(
        id: 42,
        name: 'Field Enumerator',
        email: 'field@example.org',
        role: 'enumerator',
        department: 'Field Operations',
        organizationName: 'CMRG',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: AssignmentsScreen(
            api: api,
            user: user,
            onLogout: () async {},
            draftStore: draftStore,
            offlineCollectionStore: offlineStore,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Refresh assignments'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('open-questionnaire-7')), findsOneWidget);

      await tester.tap(find.byKey(const Key('open-questionnaire-7')));
      await tester.pumpAndSettle();
      expect(find.text('Short Interview'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      online = false;
      await tester.tap(find.byTooltip('Refresh assignments'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Offline: showing the last saved assignment list'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('open-questionnaire-7')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'Offline copy of this assignment’s pinned questionnaire',
        ),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const ValueKey('question-respondent_name')),
        'Ada Example',
      );
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(
        find.byKey(const Key('questionnaire-submit')),
        find.byType(Scrollable).last,
        const Offset(0, -250),
      );
      await tester.tap(find.byKey(const Key('questionnaire-submit')));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Could not reach the CMRG server'),
        findsOneWidget,
      );
      final draftKey = InterviewDraftKey(
        userId: 42,
        assignmentId: 7,
        formId: 5,
        versionId: 12,
      );
      expect(
        draftStore.drafts[draftKey.storageKey]?.answers['respondent_name'],
        'Ada Example',
      );
    },
  );

  testWidgets('required GPS questions block submission until captured', (
    tester,
  ) async {
    useTallViewport(tester);
    var submissionCount = 0;
    final client = MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.path == '/api/forms/5/versions/12') {
        return http.Response(
          jsonEncode({
            'id': 5,
            'title': 'GPS Interview',
            'schema': {
              'fields': [
                {
                  'name': 'household_location',
                  'label': 'Household location',
                  'type': 'gps',
                  'required': true,
                },
              ],
              'groups': [],
            },
            'version_id': 12,
            'version_number': 1,
            'geofence_enabled': false,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.method == 'POST' && request.url.path == '/api/submissions') {
        submissionCount++;
        return http.Response(
          '{"id":101,"form_version_id":12}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(
      MaterialApp(
        home: QuestionnairePreviewScreen(
          api: CmrgApi(
            baseUri: Uri.parse('https://cmrg.example/api/'),
            tokenStore: MemoryTokenStore('session-token'),
            client: client,
          ),
          formId: 5,
          versionId: 12,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Household location *'), findsOneWidget);
    expect(find.text('Capture GPS answer'), findsOneWidget);
    await tester.tap(find.byKey(const Key('questionnaire-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Capture a GPS answer.'), findsOneWidget);
    expect(submissionCount, 0);
  });

  testWidgets('photo questions stay read-only without secure native storage', (
    tester,
  ) async {
    useTallViewport(tester);
    final client = MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.path == '/api/forms/5/versions/12') {
        return http.Response(
          jsonEncode({
            'id': 5,
            'title': 'Photo Interview',
            'schema': {
              'fields': [
                {
                  'name': 'site_photo',
                  'label': 'Site photo',
                  'type': 'photo',
                  'required': true,
                },
              ],
              'groups': [],
            },
            'version_id': 12,
            'version_number': 1,
            'geofence_enabled': false,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(
      MaterialApp(
        home: QuestionnairePreviewScreen(
          api: CmrgApi(
            baseUri: Uri.parse('https://cmrg.example/api/'),
            tokenStore: MemoryTokenStore('session-token'),
            client: client,
          ),
          formId: 5,
          versionId: 12,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('read-only preview'), findsOneWidget);
    expect(find.text('Question type: photo'), findsOneWidget);
    expect(find.text('Take photo or choose image'), findsNothing);
  });

  testWidgets('audio questions stay read-only without secure native storage', (
    tester,
  ) async {
    useTallViewport(tester);
    final client = MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.path == '/api/forms/5/versions/12') {
        return http.Response(
          jsonEncode({
            'id': 5,
            'title': 'Audio Interview',
            'schema': {
              'fields': [
                {
                  'name': 'interview_audio',
                  'label': 'Interview audio',
                  'type': 'audio',
                  'required': true,
                },
              ],
              'groups': [],
            },
            'version_id': 12,
            'version_number': 1,
            'geofence_enabled': false,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(
      MaterialApp(
        home: QuestionnairePreviewScreen(
          api: CmrgApi(
            baseUri: Uri.parse('https://cmrg.example/api/'),
            tokenStore: MemoryTokenStore('session-token'),
            client: client,
          ),
          formId: 5,
          versionId: 12,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('read-only preview'), findsOneWidget);
    expect(find.text('Question type: audio'), findsOneWidget);
    expect(find.text('Record audio'), findsNothing);
  });

  testWidgets('questionnaire layout adapts to phone and tablet widths', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.path == '/api/forms/5/versions/12') {
        return http.Response(
          jsonEncode({
            'id': 5,
            'title': 'Adaptive Interview',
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
            'version_id': 12,
            'version_number': 1,
            'geofence_enabled': false,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(
      MaterialApp(
        home: QuestionnairePreviewScreen(
          api: CmrgApi(
            baseUri: Uri.parse('https://cmrg.example/api/'),
            tokenStore: MemoryTokenStore('session-token'),
            client: client,
          ),
          formId: 5,
          versionId: 12,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final interviewList = find.byType(ListView);
    expect(tester.getSize(interviewList).width, 390);

    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();

    expect(tester.getSize(interviewList).width, 900);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a forbidden form response never falls back to the offline copy',
    (tester) async {
      final offlineStore = MemoryOfflineCollectionStore();
      await offlineStore.writeQuestionnaire(
        userId: 42,
        assignmentId: 7,
        questionnaire: const QuestionnaireVersion(
          id: 5,
          versionId: 12,
          versionNumber: 2,
          title: 'Cached Interview',
          schema: {
            'fields': [
              {
                'name': 'respondent_name',
                'label': 'Respondent name',
                'type': 'text',
              },
            ],
            'groups': [],
          },
          geofenceEnabled: false,
        ),
      );
      final client = MockClient(
        (_) async =>
            http.Response('{"detail":"Assignment is no longer active"}', 403),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: QuestionnairePreviewScreen(
            api: CmrgApi(
              baseUri: Uri.parse('https://cmrg.example/api/'),
              tokenStore: MemoryTokenStore('session-token'),
              client: client,
            ),
            formId: 5,
            versionId: 12,
            assignmentId: 7,
            userId: 42,
            offlineCollectionStore: offlineStore,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Assignment is no longer active'), findsOneWidget);
      expect(find.text('Cached Interview'), findsNothing);
      expect(
        find.textContaining('Offline copy of this assignment'),
        findsNothing,
      );
    },
  );
}
