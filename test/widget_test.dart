import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myportofolio_mobile/main.dart';
import 'package:myportofolio_mobile/models/experience.dart';
import 'package:myportofolio_mobile/models/project.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/utils/experience_validators.dart';

ApiClient _createMockApiClient({
  List<Map<String, dynamic>>? projects,
  List<Map<String, dynamic>>? experiences,
  bool failGetProjects = false,
  bool failGetExperiencesOnce = false,
  bool failCreateExperience401 = false,
  bool failLogin = false,
  bool failLogout = false,
}) {
  final sampleProjects = List<Map<String, dynamic>>.from(
    projects ??
        [
          {
            'id': '11111111-1111-1111-1111-111111111111',
            'title': 'MyPortfolio',
            'description': 'Full-stack Django and Flutter portfolio app.',
            'tech_stack': 'Flutter, Django',
            'project_url': 'https://example.com/myportfolio',
            'project_image_url': '',
          },
        ],
  );

  final sampleExperiences = List<Map<String, dynamic>>.from(
    experiences ??
        [
          {
            'id': '33333333-3333-3333-3333-333333333333',
            'title': 'Backend Engineering Intern',
            'category': 'internship',
            'category_display': 'Internship',
            'description': 'Built Django REST APIs and automated tests.',
            'started_at': '2026-01-15',
            'ended_at': '2026-06-15',
            'is_ongoing': false,
            'star_count': 2,
            'is_starred': false,
            'starred_by_names': 'alice, bob',
          },
        ],
  );

  bool hasFailedExperiencesOnce = false;

  return ApiClient(
    baseUrl: 'http://localhost:8000',
    client: MockClient((request) async {
      if (request.url.path == '/api/v1/projects/' && request.method == 'GET') {
        if (failGetProjects) {
          return http.Response('Internal Server Error', 500);
        }
        return http.Response(jsonEncode(sampleProjects), 200);
      }

      if (request.url.path == '/api/v1/projects/' && request.method == 'POST') {
        if (request.headers['Authorization'] != 'Token test-token') {
          return http.Response('{"detail": "Unauthorized"}', 401);
        }
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({'id': '22222222-2222-2222-2222-222222222222', ...body}),
          201,
        );
      }

      if (request.url.path == '/api/v1/experience/' &&
          request.method == 'GET') {
        if (failGetExperiencesOnce && !hasFailedExperiencesOnce) {
          hasFailedExperiencesOnce = true;
          return http.Response('Internal Server Error', 500);
        }
        return http.Response(jsonEncode(sampleExperiences), 200);
      }

      if (request.url.path == '/api/v1/experience/' &&
          request.method == 'POST') {
        if (failCreateExperience401 ||
            request.headers['Authorization'] != 'Token test-token') {
          return http.Response('{"detail": "Invalid token."}', 401);
        }
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final created = {
          'id': '44444444-4444-4444-4444-444444444444',
          ...body,
          'category_display': ExperienceValidators.categoryLabel(
            body['category'] as String? ?? 'full-time',
          ),
          'is_ongoing': body['ended_at'] == null,
          'star_count': 0,
          'is_starred': false,
          'starred_by_names': '',
        };
        sampleExperiences.insert(0, created);
        return http.Response(jsonEncode(created), 201);
      }

      if (request.url.path.startsWith('/api/v1/experience/') &&
          request.method == 'PATCH') {
        if (request.headers['Authorization'] != 'Token test-token') {
          return http.Response('{"detail": "Invalid token."}', 401);
        }
        final id = request.url.pathSegments
            .where((segment) => segment.isNotEmpty)
            .last;
        final index = sampleExperiences.indexWhere((item) => item['id'] == id);
        if (index == -1) {
          return http.Response('{"detail": "Not found."}', 404);
        }
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final updated = {
          ...sampleExperiences[index],
          ...body,
          'category_display': ExperienceValidators.categoryLabel(
            body['category'] as String? ??
                sampleExperiences[index]['category'] as String,
          ),
          'is_ongoing': body['ended_at'] == null,
        };
        sampleExperiences[index] = updated;
        return http.Response(jsonEncode(updated), 200);
      }

      if (request.url.path.startsWith('/api/v1/experience/') &&
          request.method == 'DELETE') {
        if (request.headers['Authorization'] != 'Token test-token') {
          return http.Response('{"detail": "Invalid token."}', 401);
        }
        final id = request.url.pathSegments
            .where((segment) => segment.isNotEmpty)
            .last;
        sampleExperiences.removeWhere((item) => item['id'] == id);
        return http.Response('', 204);
      }

      if (request.url.path == '/api/v1/auth/token/' &&
          request.method == 'POST') {
        if (failLogin) {
          return http.Response('{"non_field_errors": ["Invalid"]}', 400);
        }
        return http.Response(jsonEncode({'token': 'test-token'}), 200);
      }

      if (request.url.path == '/api/v1/auth/logout/' &&
          request.method == 'POST') {
        if (failLogout) {
          return http.Response('{"detail": "Invalid token"}', 401);
        }
        return http.Response('', 204);
      }

      return http.Response('Not Found', 404);
    }),
  );
}

void main() {
  group('Project model JSON serialization', () {
    test('fromJson maps snake_case fields and defaults missing image URL', () {
      final project = Project.fromJson({
        'id': 'abc-123',
        'title': 'Portfolio App',
        'description': 'A mobile app',
        'tech_stack': 'Flutter',
        'project_url': 'https://example.com',
      });

      expect(project.id, 'abc-123');
      expect(project.title, 'Portfolio App');
      expect(project.techStack, 'Flutter');
      expect(project.projectUrl, 'https://example.com');
      expect(project.projectImageUrl, '');
    });

    test('toJson omits id and outputs snake_case keys', () {
      const project = Project(
        id: 'abc-123',
        title: 'Portfolio App',
        description: 'A mobile app',
        techStack: 'Flutter',
        projectUrl: 'https://example.com',
        projectImageUrl: 'https://example.com/img.png',
      );

      final json = project.toJson();
      expect(json.containsKey('id'), isFalse);
      expect(json['title'], 'Portfolio App');
      expect(json['tech_stack'], 'Flutter');
      expect(json['project_url'], 'https://example.com');
      expect(json['project_image_url'], 'https://example.com/img.png');
    });
  });

  group('Experience model JSON serialization', () {
    test('fromJson maps snake_case fields and defaults optional fields', () {
      final experience = Experience.fromJson({
        'id': 'exp-123',
        'title': 'Research Assistant',
        'category': 'research',
        'description': 'Worked on distributed systems.',
        'started_at': '2026-02-01',
        'ended_at': null,
      });

      expect(experience.id, 'exp-123');
      expect(experience.title, 'Research Assistant');
      expect(experience.category, 'research');
      expect(experience.displayCategory, 'Research');
      expect(experience.startedAt, '2026-02-01');
      expect(experience.endedAt, isNull);
      expect(experience.effectiveIsOngoing, isTrue);
      expect(experience.starCount, 0);
      expect(experience.isStarred, isFalse);
      expect(experience.starredByNames, '');
    });

    test('toJson omits server-managed fields and outputs snake_case keys', () {
      const experience = Experience(
        id: 'exp-123',
        title: 'Software Engineer Intern',
        category: 'internship',
        categoryDisplay: 'Internship',
        description: 'Built Flutter features.',
        startedAt: '2026-01-15',
        endedAt: '2026-06-15',
        isOngoing: false,
        starCount: 5,
        isStarred: true,
        starredByNames: 'alice',
      );

      final json = experience.toJson();
      expect(json.containsKey('id'), isFalse);
      expect(json.containsKey('category_display'), isFalse);
      expect(json.containsKey('is_ongoing'), isFalse);
      expect(json.containsKey('star_count'), isFalse);
      expect(json.containsKey('is_starred'), isFalse);
      expect(json.containsKey('starred_by_names'), isFalse);
      expect(json['title'], 'Software Engineer Intern');
      expect(json['category'], 'internship');
      expect(json['description'], 'Built Flutter features.');
      expect(json['started_at'], '2026-01-15');
      expect(json['ended_at'], '2026-06-15');
    });
  });

  group('ApiClient and AuthState unit tests', () {
    test(
      'ApiClient fetches projects, obtains token, creates project, logs out',
      () async {
        final api = _createMockApiClient();

        final projects = await api.getProjects();
        expect(projects, hasLength(1));
        expect(projects.first.title, 'MyPortfolio');

        final token = await api.obtainToken('owner', 'secret');
        expect(token, 'test-token');

        final created = await api.createProject(
          const Project(
            title: 'Burhan',
            description: 'Burhanpedia',
            techStack: 'Flutter, Django',
            projectUrl: 'https://example.com',
          ),
          token: token,
        );
        expect(created.id, '22222222-2222-2222-2222-222222222222');
        expect(created.title, 'Burhan');

        await api.logout(token: token);
      },
    );

    test('ApiClient performs Experience GET, POST, PATCH, DELETE and throws ApiException on 401', () async {
      final api = _createMockApiClient();

      final initialList = await api.getExperiences();
      expect(initialList, hasLength(1));
      expect(initialList.first.title, 'Backend Engineering Intern');

      expect(
        () => api.createExperience(
          const Experience(
            title: 'Unauthorized',
            category: 'full-time',
            description: 'Should fail',
            startedAt: '2026-03-01',
          ),
          token: 'wrong-token',
        ),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 401),
        ),
      );

      final created = await api.createExperience(
        const Experience(
          title: 'Mobile Engineer',
          category: 'full-time',
          description: 'Flutter & DRF',
          startedAt: '2026-07-01',
        ),
        token: 'test-token',
      );
      expect(created.id, '44444444-4444-4444-4444-444444444444');
      expect(created.displayCategory, 'Full-Time');
      expect(created.effectiveIsOngoing, isTrue);

      final updated = await api.updateExperience(
        created.id!,
        const Experience(
          title: 'Senior Mobile Engineer',
          category: 'full-time',
          description: 'Updated description',
          startedAt: '2026-07-01',
          endedAt: '2026-10-01',
        ),
        token: 'test-token',
      );
      expect(updated.title, 'Senior Mobile Engineer');
      expect(updated.endedAt, '2026-10-01');
      expect(updated.effectiveIsOngoing, isFalse);

      await api.deleteExperience(created.id!, token: 'test-token');
      final afterDelete = await api.getExperiences();
      expect(afterDelete, hasLength(1));
    });

    test('AuthState clears token even if server logout fails', () async {
      final api = _createMockApiClient(failLogout: true);
      final authState = AuthState(api);

      expect(authState.isLoggedIn, isFalse);
      await authState.login('owner', 'secret');
      expect(authState.isLoggedIn, isTrue);
      expect(authState.token, 'test-token');

      await authState.logout();
      expect(authState.isLoggedIn, isFalse);
      expect(authState.token, isNull);
    });
  });

  group('ExperienceValidators unit tests', () {
    test('validateTitle rejects empty, whitespace, and > 255 characters', () {
      expect(
        ExperienceValidators.validateTitle(null),
        'Judul pengalaman tidak boleh kosong!',
      );
      expect(
        ExperienceValidators.validateTitle('   '),
        'Judul pengalaman tidak boleh kosong!',
      );
      expect(
        ExperienceValidators.validateTitle('a' * 256),
        'Judul pengalaman maksimal 255 karakter!',
      );
      expect(
        ExperienceValidators.validateTitle('Software Engineer Intern'),
        isNull,
      );
    });

    test('validateDescription rejects empty and whitespace-only values', () {
      expect(
        ExperienceValidators.validateDescription(''),
        'Deskripsi pengalaman tidak boleh kosong!',
      );
      expect(
        ExperienceValidators.validateDescription('   \n\t '),
        'Deskripsi pengalaman tidak boleh kosong!',
      );
      expect(
        ExperienceValidators.validateDescription('Membangun API dan UI.'),
        isNull,
      );
    });

    test('validateStartDate and validateEndDate enforce date ordering', () {
      final DateTime start = DateTime(2026, 6, 15);
      final DateTime beforeStart = DateTime(2026, 6, 10);
      final DateTime afterStart = DateTime(2026, 11, 15);

      expect(
        ExperienceValidators.validateStartDate(null),
        'Tanggal mulai wajib dipilih!',
      );
      expect(ExperienceValidators.validateStartDate(start), isNull);

      expect(
        ExperienceValidators.validateEndDate(
          beforeStart,
          startDate: start,
          isOngoing: false,
        ),
        'Tanggal selesai tidak boleh sebelum tanggal mulai!',
      );
      expect(
        ExperienceValidators.validateEndDate(
          beforeStart,
          startDate: start,
          isOngoing: true,
        ),
        isNull,
      );
      expect(
        ExperienceValidators.validateEndDate(
          afterStart,
          startDate: start,
          isOngoing: false,
        ),
        isNull,
      );
    });

    test(
      'formatDate, toIsoDate, parseIsoDate, and formatDuration work properly',
      () {
        final DateTime start = DateTime(2025, 1, 10);
        final DateTime end = DateTime(2026, 3, 10);

        expect(ExperienceValidators.formatDate(start), '10 Jan 2025');
        expect(ExperienceValidators.toIsoDate(start), '2025-01-10');
        expect(ExperienceValidators.parseIsoDate('2025-01-10'), start);
        expect(ExperienceValidators.parseIsoDate(null), isNull);
        expect(
          ExperienceValidators.formatDuration(start, end, isOngoing: false),
          '1 tahun 2 bulan',
        );
        expect(
          ExperienceValidators.formatDuration(start, null, isOngoing: true),
          'Sedang berlangsung sejak 10 Jan 2025',
        );
      },
    );
  });

  testWidgets('MyPortfolio homepage displays profile info and action buttons', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(MyApp(apiClient: _createMockApiClient()));

    expect(find.text('NPM'), findsOneWidget);
    expect(find.text('2506624266'), findsOneWidget);
    expect(find.text('Name'), findsOneWidget);
    expect(find.text('Ahsan Rifqi Prasetyo'), findsOneWidget);
    expect(find.text('Class'), findsOneWidget);
    expect(find.text('PBP F'), findsOneWidget);

    const List<String> buttonNames = [
      'Lihat Proyek',
      'Tambah Proyek',
      'Lihat Education',
      'Tambah Education',
      'Lihat Skills',
      'Tambah Skills',
      'Lihat Experience',
      'Tambah Experience',
      'Logout',
    ];

    for (final String name in buttonNames) {
      expect(find.text(name), findsOneWidget);
    }

    await tester.tap(find.text('Lihat Education'));
    await tester.pump();
    expect(
      find.text('Kamu telah menekan tombol Lihat Education!'),
      findsOneWidget,
    );
  });

  testWidgets(
    'Lihat Proyek loads public projects and opens ProjectDetailScreen',
    (WidgetTester tester) async {
      await tester.pumpWidget(MyApp(apiClient: _createMockApiClient()));

      await tester.tap(find.text('Lihat Proyek'));
      await tester.pumpAndSettle();

      expect(find.text('Achievements: Projects'), findsOneWidget);
      expect(find.text('MyPortfolio'), findsOneWidget);
      expect(find.text('Flutter, Django'), findsOneWidget);

      await tester.tap(find.text('MyPortfolio'));
      await tester.pumpAndSettle();

      expect(find.text('https://example.com/myportfolio'), findsOneWidget);
    },
  );

  testWidgets('ProjectListScreen shows empty state when API returns []', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MyApp(apiClient: _createMockApiClient(projects: const [])),
    );

    await tester.tap(find.text('Lihat Proyek'));
    await tester.pumpAndSettle();

    expect(find.text('No projects found.'), findsOneWidget);
  });

  testWidgets(
    'Lihat Experience loads public experiences, opens detail, and supports Retry on error',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MyApp(apiClient: _createMockApiClient(failGetExperiencesOnce: true)),
      );

      await tester.ensureVisible(find.text('Lihat Experience'));
      await tester.tap(find.text('Lihat Experience'));
      await tester.pumpAndSettle();

      // First request fails -> Retry button should appear.
      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Experiences'), findsOneWidget);
      expect(find.text('Backend Engineering Intern'), findsOneWidget);
      expect(
        find.text('Internship • 15 Jan 2026 - 15 Jun 2026'),
        findsOneWidget,
      );

      // Open detail screen and verify all fields are rendered.
      await tester.tap(find.text('Backend Engineering Intern'));
      await tester.pumpAndSettle();

      expect(find.text('Internship'), findsOneWidget);
      expect(find.text('Selesai'), findsOneWidget);
      expect(find.text('2 Stars'), findsOneWidget);
      expect(find.text('15 Jan 2026'), findsOneWidget);
      expect(find.text('15 Jun 2026'), findsOneWidget);
      expect(find.text('5 bulan'), findsOneWidget);
      expect(
        find.text('Built Django REST APIs and automated tests.'),
        findsOneWidget,
      );
      expect(find.text('alice, bob'), findsOneWidget);
    },
  );

  testWidgets('ExperienceListScreen shows empty state when API returns []', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MyApp(apiClient: _createMockApiClient(experiences: const [])),
    );

    await tester.ensureVisible(find.text('Lihat Experience'));
    await tester.tap(find.text('Lihat Experience'));
    await tester.pumpAndSettle();

    expect(find.text('No experiences found.'), findsOneWidget);
  });

  testWidgets('Tambah Proyek requires login, then validates and submits form', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(MyApp(apiClient: _createMockApiClient()));

    await tester.tap(find.text('Tambah Proyek'));
    await tester.pumpAndSettle();
    expect(find.text('Login'), findsWidgets);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Username'),
      'owner',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'secret',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.pumpAndSettle();

    expect(find.text('Add Project Form'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(find.text('Title cannot be empty!'), findsOneWidget);
    expect(find.text('Description cannot be empty!'), findsOneWidget);
    expect(find.text('Tech stack cannot be empty!'), findsOneWidget);
    expect(find.text('Project URL cannot be empty!'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title'),
      'Burhan',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Description'),
      'Burhanpedia',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tech Stack'),
      'Flutter, Django',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Project URL'),
      'https://example.com',
    );

    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Project saved successfully!'), findsOneWidget);
    expect(find.text('Title: Burhan'), findsOneWidget);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Project saved successfully!'), findsNothing);
  });

  testWidgets(
    'LeftDrawer switches between Login and Logout and lists Experiences',
    (WidgetTester tester) async {
      await tester.pumpWidget(MyApp(apiClient: _createMockApiClient()));

      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Projects'), findsOneWidget);
      expect(find.text('Add Project'), findsOneWidget);
      expect(find.text('Experiences'), findsOneWidget);
      expect(find.text('Add Experience'), findsOneWidget);
      expect(find.text('Login'), findsOneWidget);

      await tester.tap(find.text('Login'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Username'),
        'owner',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'secret',
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      expect(find.text('Logout'), findsWidgets);

      await tester.tap(find.text('Add Project'));
      await tester.pumpAndSettle();
      expect(find.text('Add Project Form'), findsOneWidget);
    },
  );

  testWidgets(
    'Tambah Experience requires login, validates fields, submits POST, and navigates to list',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MyApp(apiClient: _createMockApiClient()));

      await tester.ensureVisible(find.text('Tambah Experience'));
      await tester.tap(find.text('Tambah Experience'));
      await tester.pumpAndSettle();

      // Logged out -> redirected to LoginScreen.
      expect(find.text('Login'), findsWidgets);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Username'),
        'owner',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'secret',
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pumpAndSettle();

      expect(find.text('Tambah Experience'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Validate empty submission.
      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(find.text('Judul pengalaman tidak boleh kosong!'), findsOneWidget);
      expect(
        find.text('Deskripsi pengalaman tidak boleh kosong!'),
        findsOneWidget,
      );
      expect(find.text('Tanggal mulai wajib dipilih!'), findsOneWidget);

      await tester.ensureVisible(
        find.widgetWithText(TextFormField, 'Judul Pengalaman'),
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Judul Pengalaman'),
        'Software Engineer Intern',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Deskripsi Pengalaman'),
        'Mengembangkan aplikasi Flutter dan REST API Django.',
      );

      await tester.ensureVisible(find.text('Full-Time'));
      await tester.tap(find.text('Full-Time'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Internship').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Pilih tanggal mulai'));
      await tester.tap(find.text('Pilih tanggal mulai'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Masih berlangsung (Present)'));
      await tester.tap(find.text('Masih berlangsung (Present)'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(find.text('Experience berhasil ditambahkan!'), findsOneWidget);
      expect(find.text('Judul: Software Engineer Intern'), findsOneWidget);
      expect(find.text('Kategori: Internship'), findsOneWidget);

      await tester.tap(find.text('Lihat Daftar'));
      await tester.pumpAndSettle();

      expect(find.text('Experiences'), findsOneWidget);
      expect(find.text('Software Engineer Intern'), findsOneWidget);
    },
  );

  testWidgets(
    'ExperienceFormPage clears session and prompts login on HTTP 401',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MyApp(apiClient: _createMockApiClient(failCreateExperience401: true)),
      );

      await tester.ensureVisible(find.text('Tambah Experience'));
      await tester.tap(find.text('Tambah Experience'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Username'),
        'owner',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'secret',
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pumpAndSettle();

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Judul Pengalaman'),
        'Revoked Token Test',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Deskripsi Pengalaman'),
        'Simulates deleted token on backend.',
      );
      await tester.ensureVisible(find.text('Pilih tanggal mulai'));
      await tester.tap(find.text('Pilih tanggal mulai'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      // After 401, LoginScreen is shown again.
      expect(find.widgetWithText(ElevatedButton, 'Login'), findsOneWidget);
    },
  );

  testWidgets(
    'ExperienceDetailScreen supports authenticated Edit (PATCH) and Delete (DELETE)',
    (WidgetTester tester) async {
      await tester.pumpWidget(MyApp(apiClient: _createMockApiClient()));

      // Open public ExperienceListScreen -> tap item -> DetailScreen.
      await tester.ensureVisible(find.text('Lihat Experience'));
      await tester.tap(find.text('Lihat Experience'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Backend Engineering Intern'));
      await tester.pumpAndSettle();

      // Tap Edit while logged out -> LoginScreen -> login -> Edit form.
      await tester.tap(find.byTooltip('Edit Experience'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Username'),
        'owner',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'secret',
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Experience'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Judul Pengalaman'),
        'Lead Backend Intern',
      );
      await tester.ensureVisible(find.text('Perbarui'));
      await tester.tap(find.text('Perbarui'));
      await tester.pumpAndSettle();

      // Back on detail screen with updated title.
      expect(find.text('Lead Backend Intern'), findsWidgets);

      // Delete the experience.
      await tester.tap(find.byTooltip('Hapus Experience'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus Experience?'), findsOneWidget);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Hapus'));
      await tester.pumpAndSettle();

      // Returned to refreshed ExperienceListScreen which is now empty.
      expect(find.text('No experiences found.'), findsOneWidget);
    },
  );
}
