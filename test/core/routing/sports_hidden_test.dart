import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:latinterritory/core/routing/app_router.dart';
import 'package:latinterritory/core/theme/lt_colors.dart';
import 'package:latinterritory/features/auth/providers/auth_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_http_adapter.dart';

class _GuestAuth extends AuthNotifier {
  @override
  Future<AuthState> build() async => const AuthState();
}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // API-Football is suspended: the section would only show empty tables.
  testWidgets('sports is not offered on Home and /sports goes back there',
      (tester) async {
    final adapter = FakeHttpAdapter((_) => jsonBody(404, {'error': 'x'}));
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        authStateProvider.overrideWith(_GuestAuth.new),
        dioProvider.overrideWithValue(
          Dio(BaseOptions(baseUrl: 'https://api.test'))
            ..httpClientAdapter = adapter,
        ),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(routerProvider);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: ThemeData(extensions: const [LTColors.light]),
        routerConfig: router,
      ),
    ));
    await tester.pump(const Duration(seconds: 1));

    expect(adapter.requests.map((r) => r.path),
        isNot(contains(startsWith('/api/sports'))));

    router.go('/sports');
    await tester.pump(const Duration(seconds: 1));

    expect(router.state.matchedLocation, '/home');
    await tester.pumpWidget(const SizedBox());
  });
}
