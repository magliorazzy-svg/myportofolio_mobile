import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myportofolio_mobile/main.dart';
import 'package:myportofolio_mobile/models/achievement.dart';
import 'package:myportofolio_mobile/screens/achievement_form.dart';
import 'package:myportofolio_mobile/screens/achievement_list_screen.dart';
import 'package:myportofolio_mobile/screens/login_screen.dart';
import 'package:myportofolio_mobile/services/api_client.dart';

http.Response _json(Object body, int status) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

Map<String, dynamic> _entry(String id, String title) => {
  'id': id,
  'title': title,
  'event': 'ONSB',
  'category': 'academic',
  'category_display': 'Academic',
  'description': 'Won it.',
  'year': 2025,
  'star_count': 2,
};

/// A fake Django backend for the achievement endpoints.
class FakeBackend {
  FakeBackend() : entries = [_entry('a1', 'Gold Medalist')];

  final List<Map<String, dynamic>> entries;
  final List<http.Request> requests = [];
  int? failWritesWith;

  late final http.Client client = MockClient(_handle);

  Future<http.Response> _handle(http.Request request) async {
    requests.add(request);
    final path = request.url.path;

    if (path == '/api/v1/auth/token/') return _json({'token': 'abc'}, 200);
    if (path == '/api/v1/auth/logout/') return http.Response('', 204);
    if (request.method == 'GET') return _json(entries, 200);

    if (request.headers['Authorization'] != 'Token abc') {
      return _json({'detail': 'Invalid token.'}, 401);
    }
    if (failWritesWith != null) {
      return _json({'detail': 'No.'}, failWritesWith!);
    }
    final id = path.split('/').where((part) => part.isNotEmpty).last;
    if (request.method == 'DELETE') {
      entries.removeWhere((entry) => entry['id'] == id);
      return http.Response('', 204);
    }
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    final saved = {
      ...body,
      'id': request.method == 'POST' ? 'new' : id,
      'category_display': 'Academic',
    };
    if (request.method == 'PATCH') {
      entries.removeWhere((entry) => entry['id'] == id);
    }
    entries.add(saved);
    return _json(saved, request.method == 'POST' ? 201 : 200);
  }
}

ApiClient apiFor(FakeBackend backend) =>
    ApiClient(client: backend.client, baseUrl: 'http://test');

/// Lets the SnackBar of the previous step (about 4 seconds) go away.
Future<void> waitForSnackBar(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

Future<void> openList(WidgetTester tester, FakeBackend backend) async {
  await tester.pumpWidget(MyApp(apiClient: apiFor(backend)));
  await tester.ensureVisible(find.text('View Achievements'));
  await tester.tap(find.text('View Achievements'));
  await tester.pumpAndSettle();
  await waitForSnackBar(tester);
}

Future<void> logIn(WidgetTester tester) async {
  await tester.enterText(find.byType(TextFormField).at(0), 'owner');
  await tester.enterText(find.byType(TextFormField).at(1), 'secret');
  await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
  await tester.pumpAndSettle();
}

Future<void> fillAndSave(WidgetTester tester, String title) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), title);
  await tester.enterText(fields.at(1), 'OSN');
  await tester.enterText(fields.at(2), 'Description');
  await tester.enterText(fields.at(3), '2024');
  await tester.ensureVisible(find.text('Save'));
  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();
}

void main() {
  group('ApiClient achievements', () {
    const achievement = Achievement(
      title: 'T',
      event: 'E',
      category: 'academic',
      description: 'D',
      year: 2025,
    );

    test('getAchievements parses the snake_case fields', () async {
      final result = await apiFor(FakeBackend()).getAchievements();

      expect(result.single.categoryDisplay, 'Academic');
      expect(result.single.starCount, 2);
    });

    test('create sends the token and leaves out read-only fields', () async {
      final backend = FakeBackend();
      await apiFor(backend).createAchievement(achievement, token: 'abc');

      final request = backend.requests.last;
      expect(request.method, 'POST');
      expect(request.headers['Authorization'], 'Token abc');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body.keys, ['title', 'event', 'category', 'description', 'year']);
    });

    test('update uses PATCH and delete uses DELETE on the entry', () async {
      final backend = FakeBackend();
      final api = apiFor(backend);

      await api.updateAchievement('a1', achievement, token: 'abc');
      expect(backend.requests.last.method, 'PATCH');
      expect(backend.requests.last.url.path, '/api/v1/achievements/a1/');

      await api.deleteAchievement('a1', token: 'abc');
      expect(backend.requests.last.method, 'DELETE');
    });

    test('a bad token throws an ApiException with status 401', () async {
      await expectLater(
        apiFor(FakeBackend()).createAchievement(achievement, token: 'old'),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 401),
        ),
      );
    });
  });

  group('Achievement screens', () {
    testWidgets('the list and the detail are public', (tester) async {
      final backend = FakeBackend();
      await openList(tester, backend);
      expect(find.byType(AchievementListScreen), findsOneWidget);

      await tester.tap(find.text('Gold Medalist'));
      await tester.pumpAndSettle();
      expect(find.text('Category: Academic'), findsOneWidget);
      expect(find.text('Stars: 2'), findsOneWidget);
      expect(
        backend.requests.any((r) => r.headers.containsKey('Authorization')),
        isFalse,
      );
    });

    testWidgets('adding asks for a login and the new entry appears', (
      tester,
    ) async {
      await openList(tester, FakeBackend());
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);

      await logIn(tester);
      await fillAndSave(tester, 'Silver Medalist');
      await tester.tap(find.text('View list'));
      await tester.pumpAndSettle();

      expect(find.byType(AchievementFormPage), findsNothing);
      expect(find.text('Silver Medalist'), findsOneWidget);
    });

    testWidgets('editing prefills the form and updates the list', (
      tester,
    ) async {
      await openList(tester, FakeBackend());
      await tester.tap(find.text('Gold Medalist'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();
      await logIn(tester);

      expect(find.text('Edit Achievement'), findsOneWidget);
      expect(find.text('Gold Medalist'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).at(0), 'Renamed');
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.byType(AchievementListScreen), findsOneWidget);
      expect(find.text('Renamed'), findsOneWidget);
      expect(find.text('Gold Medalist'), findsNothing);
    });

    testWidgets('deleting asks to confirm and removes the entry', (
      tester,
    ) async {
      await openList(tester, FakeBackend());
      await tester.tap(find.text('Gold Medalist'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete'));
      await tester.pumpAndSettle();
      await logIn(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(find.text('No achievements found.'), findsOneWidget);
    });

    testWidgets('a 401 clears the session and asks for a login again', (
      tester,
    ) async {
      final backend = FakeBackend()..failWritesWith = 401;
      await openList(tester, backend);
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await logIn(tester);
      await fillAndSave(tester, 'Silver Medalist');

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(
        find.text('Your session expired. Please log in again.'),
        findsOneWidget,
      );
    });
  });
}
