import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:latinterritory/core/networking/error_interceptor.dart';
import 'package:latinterritory/core/theme/lt_colors.dart';
import 'package:latinterritory/features/auth/data/models/auth_models.dart';
import 'package:latinterritory/features/auth/providers/auth_provider.dart';
import 'package:latinterritory/features/categories/application/category_providers.dart';
import 'package:latinterritory/features/jobs/data/models/job_models.dart';
import 'package:latinterritory/features/jobs/providers/job_providers.dart';
import 'package:latinterritory/features/jobs/ui/job_detail_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/fake_http_adapter.dart';

const _button = 'Reportar anuncio sospechoso';
const _submit = 'Enviar reporte';
const _scam = 'Posible estafa o información falsa';

JobDetail _job({String? userId}) => JobDetail(
      id: 'job-1',
      title: 'Barista',
      category: 'Otros',
      description: 'Turnos de mañana',
      location: 'Brisbane',
      jobType: 'Casual',
      hourlyRate: 30,
      userId: userId,
      createdAt: DateTime.utc(2026, 12, 1),
      expiresAt: DateTime.utc(2027, 1, 30),
    );

void main() {
  late FakeHttpAdapter adapter;

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> open(
    WidgetTester tester, {
    User? user = testUser,
    String? ownerId = 'someone-else',
    int status = 201,
  }) async {
    adapter = FakeHttpAdapter((_) => jsonBody(status, status == 201 ? {'success': true} : {'error': 'backend text'}));
    final dio = Dio(BaseOptions(baseUrl: 'https://example.com'))
      ..httpClientAdapter = adapter
      ..interceptors.add(ErrorInterceptor());
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authStateProvider.overrideWith(() => FakeAuthNotifier(user)),
        dioProvider.overrideWithValue(dio),
        jobDetailProvider.overrideWith((ref, id) async => _job(userId: ownerId)),
        jobCategoriesProvider.overrideWith((ref) async => []),
      ],
      child: MaterialApp(
        theme: ThemeData(extensions: const [LTColors.light]),
        home: const JobDetailScreen(jobId: 'job-1'),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> send(WidgetTester tester, {String? details}) async {
    await tester.tap(find.text(_button));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_scam));
    await tester.pumpAndSettle();
    if (details != null) await tester.enterText(find.byType(TextField), details);
    await tester.tap(find.text(_submit));
    await tester.pumpAndSettle();
  }

  testWidgets('sends the chosen reason and trimmed details, then thanks the user', (tester) async {
    await open(tester);
    await send(tester, details: '  Pide dinero por adelantado  ');

    expect(adapter.requests.single.method, 'POST');
    expect(adapter.requests.single.path, '/api/jobs/job-1/report');
    expect(adapter.requests.single.data, {'reason': 'MISINFORMATION', 'details': 'Pide dinero por adelantado'});
    expect(find.text(_submit), findsNothing);
    expect(find.text('Gracias. Nuestro equipo revisará este anuncio.'), findsOneWidget);
  });

  testWidgets('omits blank details', (tester) async {
    await open(tester);
    await send(tester, details: '   ');

    expect(adapter.requests.single.data, {'reason': 'MISINFORMATION'});
  });

  testWidgets('does not send anything until a reason is chosen', (tester) async {
    await open(tester);
    await tester.tap(find.text(_button));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_submit));
    await tester.pumpAndSettle();

    expect(adapter.requests, isEmpty);
    expect(find.text(_submit), findsOneWidget);
  });

  for (final (status, message) in [
    (403, 'No puedes reportar tu propia oferta.'),
    (404, 'Esta oferta ya no está disponible.'),
    (409, 'Ya reportaste esta oferta.'),
    (429, 'Has enviado demasiados reportes. Inténtalo más tarde.'),
    (500, 'No pudimos enviar tu reporte. Intenta nuevamente.'),
  ]) {
    testWidgets('a $status keeps the form open and explains why', (tester) async {
      await open(tester, status: status);
      await send(tester);

      expect(find.text(message), findsOneWidget);
      expect(find.text(_submit), findsOneWidget);
    });
  }

  testWidgets('asks to sign in instead of showing the form without a session', (tester) async {
    await open(tester, user: null);
    await tester.tap(find.text(_button));
    await tester.pumpAndSettle();

    expect(find.text('Inicia sesión para reportar'), findsOneWidget);
    expect(find.text(_submit), findsNothing);
  });

  testWidgets('owners cannot report their own offer', (tester) async {
    await open(tester, ownerId: testUser.id);

    expect(find.text('Barista'), findsOneWidget);
    expect(find.text(_button), findsNothing);
  });
}
