import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:latinterritory/core/routing/app_router.dart';
import 'package:latinterritory/core/theme/lt_colors.dart';
import 'package:latinterritory/features/auth/providers/auth_provider.dart';
import 'package:latinterritory/features/forums/data/forum_repository.dart';
import 'package:latinterritory/features/forums/data/models/forum_models.dart';
import 'package:latinterritory/features/forums/providers/forum_providers.dart';
import 'package:latinterritory/features/forums/ui/archived_forums_screen.dart';
import 'package:latinterritory/features/forums/utils/closing_day.dart';
import 'package:latinterritory/shared/widgets/lt_composer.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/fake_http_adapter.dart';

Forum _forum(String id, DateTime endDate, {bool isActive = false}) => Forum(
      id: id,
      name: 'Foro $id',
      description: 'Descripción',
      slug: id,
      topic: 'housing',
      startDate: endDate.subtract(const Duration(days: 1)),
      endDate: endDate,
      isActive: isActive,
      postsCount: 1,
    );

final _date = DateTime.utc(2026, 12, 20);
const _author = PostAuthor(id: 'u2', nickname: 'Ana');
final _post = ForumPost(id: 'p1', content: 'Hola a todos', likesCount: 3, createdAt: _date, updatedAt: _date, author: _author);
final _comment = ForumComment(id: 'c1', content: 'Hola Ana', likesCount: 7, createdAt: _date, updatedAt: _date, author: _author);

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('requests the last 30 days, like the web', () async {
    final adapter = FakeHttpAdapter((_) => jsonBody(200, {
          'success': true,
          'data': [
            {
              'id': 'f1', 'name': 'Vivienda', 'description': 'd', 'slug': 's', 'topic': 'housing',
              'startDate': '2026-12-29T14:00:00.000Z', 'endDate': '2026-12-30T13:59:59.000Z',
              'isActive': false, 'isArchived': true, 'postsCount': 5,
            },
          ],
        }));
    final dio = Dio(BaseOptions(baseUrl: 'https://example.com'))..httpClientAdapter = adapter;

    final forums = await ForumRepository(dio: dio).getArchivedForums();

    expect(adapter.requests.single.path, '/api/forums/archived');
    expect(adapter.requests.single.queryParameters, {'days': 30});
    expect(forums.single.isActive, isFalse);
  });

  test('closing days follow Brisbane, whatever the phone time zone is', () {
    // 13:59 UTC is still the 30th in Brisbane; 14:00 UTC is already the 31st.
    final groups = groupByClosingDay(
      [
        _forum('late', DateTime.utc(2026, 12, 30, 14)),
        _forum('a', DateTime.utc(2026, 12, 30, 13, 59)),
        _forum('b', DateTime.utc(2026, 12, 30, 3)),
      ],
      now: DateTime.utc(2026, 12, 30, 20).toLocal(),
    );

    expect(groups.map((g) => g.daysAgo), [0, 1]);
    expect(groups.map((g) => g.day), [DateTime.utc(2026, 12, 31), DateTime.utc(2026, 12, 30)]);
    expect(groups.last.forums.map((f) => f.id), ['a', 'b']);
  });

  testWidgets('lists the archive by day and shows an empty state', (tester) async {
    Future<void> pump(List<Forum> forums) async {
      await tester.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [archivedForumsProvider.overrideWith((ref) async => forums)],
        child: MaterialApp(theme: ThemeData(extensions: const [LTColors.light]), home: const ArchivedForumsScreen()),
      ));
      await tester.pumpAndSettle();
    }

    await pump([_forum('f1', DateTime.now().toUtc())]);
    expect(find.text('Hoy'), findsOneWidget);
    expect(find.text('Foro f1'), findsOneWidget);
    expect(find.text('Archivado'), findsOneWidget);

    await pump([]);
    expect(find.text('Aún no hay foros anteriores'), findsOneWidget);
  });

  group('through the real router', () {
    late GoRouter router;

    Future<void> open(WidgetTester tester, {required bool active}) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final forum = _forum('f1', DateTime.now().toUtc(), isActive: active);
      final container = ProviderContainer(overrides: [
        authStateProvider.overrideWith(() => FakeAuthNotifier(testUser)),
        dioProvider.overrideWithValue(Dio(BaseOptions(baseUrl: 'https://example.com'))..httpClientAdapter = FakeHttpAdapter((_) => jsonBody(404, {'error': 'x'}))),
        forumsProvider.overrideWith((ref) async => active ? [forum] : []),
        archivedForumsProvider.overrideWith((ref) async => active ? [] : [forum]),
        forumPostsProvider.overrideWith((ref, id) async => PaginatedPosts(posts: [_post], page: 1, limit: 50)),
        postCommentsProvider.overrideWith((ref, id) async => [_comment]),
      ]);
      addTearDown(container.dispose);
      await container.read(authStateProvider.future);
      router = container.read(routerProvider);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: ThemeData(extensions: const [LTColors.light]), routerConfig: router),
      ));
      router.go('/forums');
      await tester.pumpAndSettle();
    }

    testWidgets('an archived forum can be read but not changed', (tester) async {
      await open(tester, active: false);
      await tester.tap(find.text('Ver foros anteriores'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Foro f1'));
      await tester.pumpAndSettle();

      expect(find.text('Hola a todos'), findsOneWidget);
      expect(find.textContaining('Este foro está archivado'), findsOneWidget);
      expect(find.byType(LtComposer), findsNothing);
      expect(find.byIcon(Icons.flag_outlined), findsNothing);

      await tester.tap(find.text('Hola a todos'));
      await tester.pumpAndSettle();

      expect(find.text('Hola Ana'), findsOneWidget);
      expect(find.textContaining('Este foro está archivado'), findsOneWidget);
      expect(find.byType(LtComposer), findsNothing);
      for (final heart in tester.widgetList<Icon>(find.byIcon(Icons.favorite_border))) {
        expect(heart.color, LTColors.light.ink3);
      }
    });

    testWidgets('an active forum still accepts posts and comments', (tester) async {
      await open(tester, active: true);
      await tester.tap(find.text('Foro f1'));
      await tester.pumpAndSettle();
      expect(find.byType(LtComposer), findsOneWidget);
      expect(find.byIcon(Icons.flag_outlined), findsOneWidget);

      await tester.tap(find.text('Hola a todos'));
      await tester.pumpAndSettle();
      expect(find.byType(LtComposer), findsOneWidget);
      expect(find.textContaining('Este foro está archivado'), findsNothing);
    });
  });
}
