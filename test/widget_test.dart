import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mc_express/core/routes/app_routes.dart';
import 'package:mc_express/core/theme/app_theme.dart';
import 'package:mc_express/features/booking/presentation/quote_request_screen.dart';
import 'package:mc_express/features/home/presentation/home_screen.dart';
import 'package:mc_express/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, WidgetBuilder> get _testRoutes {
  return Map<String, WidgetBuilder>.from(AppRoutes.routes)
    ..remove(AppRoutes.splash);
}

void main() {
  testWidgets('Shows guest welcome and opens professional search', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Encuentra profesionales cerca de ti'), findsOneWidget);

    await tester.ensureVisible(find.text('Explorar servicios'));
    await tester.tap(find.text('Explorar servicios'));
    await tester.pumpAndSettle();

    expect(find.text('Profesionales cerca de ti'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('No se pudieron cargar profesionales.'), findsOneWidget);
  });

  testWidgets('Shows the map-first home flow', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: const HomeScreen(),
        routes: _testRoutes,
      ),
    );

    expect(find.text('Punto de servicio'), findsOneWidget);
    expect(find.text('¿Qué servicio necesitas?'), findsOneWidget);
    expect(find.byIcon(Icons.navigation_rounded), findsOneWidget);
  });

  testWidgets('Opens the quote request screen', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: const QuoteRequestScreen(),
      ),
    );

    expect(find.text('Solicitar cotización'), findsOneWidget);
    expect(find.text('BUSCAR PROFESIONAL'), findsOneWidget);
  });

  testWidgets('Keeps the wallet recharge flow available', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'MC Express',
        theme: AppTheme.light,
        initialRoute: AppRoutes.recharge,
        routes: AppRoutes.routes,
      ),
    );

    expect(find.text('RECARGAR CUENTA'), findsOneWidget);
    expect(find.text('CONFIRMAR RECARGA'), findsOneWidget);
  });
}
