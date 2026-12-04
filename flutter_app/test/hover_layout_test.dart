import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:movea/data/local_backend.dart';
import 'package:movea/main.dart';
import 'package:movea/services/api.dart';
import 'package:movea/state/cart_controller.dart';
import 'package:movea/theme/app_theme.dart';
import 'package:movea/widgets/common.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Regresión: pasar el mouse por cada pantalla no debe lanzar errores de layout
/// ("RenderBox.size accessed beyond the scope of resize" / "Cannot hit test a render
/// box that has never been laid out"). Ocurría con el `Tooltip` de Material dentro de
/// las páginas; ahora se usa `MoveaTooltip`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  AppText.useGoogleFonts = false;

  const ballet = '00000000-0000-0000-0000-000000000011';
  const student = ('alumno@movea.dance', 'alumno123');
  const admin = ('admin@movea.dance', 'admin123');
  const routes = [
    ('/', student),
    ('/catalog', student),
    ('/course/$ballet', student),
    ('/my-courses', student),
    ('/learn/$ballet', student),
    ('/profile', student),
    ('/admin', admin),
    ('/admin/course/$ballet', admin),
  ];

  for (final (route, (email, password)) in routes) {
    testWidgets('hover $route', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final backend = LocalBackend();
      await tester.runAsync(() async {
        await backend.init();
        await backend.signIn(email, password);
        await backend.fetchCourses();
      });
      Api.backend = backend;

      await tester.pumpWidget(MultiProvider(
        providers: appProviders(backend, CartController()),
        child: const MoveaApp(),
      ));

      final errors = <FlutterErrorDetails>[];
      final original = FlutterError.onError;
      FlutterError.onError = errors.add;

      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(route);
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 100));
      }

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(5, 5));
      outer:
      for (var y = 20.0; y < 900; y += 60) {
        for (var x = 20.0; x < 1440; x += 120) {
          await mouse.moveTo(Offset(x, y));
          // Tiempo suficiente para que aparezcan los tooltips.
          await tester.pump(const Duration(milliseconds: 450));
          if (errors.isNotEmpty) break outer;
        }
      }

      await tester.pumpWidget(const SizedBox());
      FlutterError.onError = original;

      if (errors.isNotEmpty) {
        fail(errors.take(2).map((e) => '${e.exceptionAsString().split('\n').first}\n${e.stack.toString().split('\n').take(10).join('\n')}').join('\n---\n'));
      }
    });
  }

  testWidgets('MoveaTooltip muestra el texto al pasar el mouse sobre la tarjeta', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final backend = LocalBackend();
    await tester.runAsync(() async {
      await backend.init();
      await backend.signIn(student.$1, student.$2);
      await backend.fetchCourses();
    });
    Api.backend = backend;

    await tester.pumpWidget(MultiProvider(
      providers: appProviders(backend, CartController()),
      child: const MoveaApp(),
    ));
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/catalog');
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 100));
    }

    final tooltip = find.byType(MoveaTooltip).first;
    final message = tester.widget<MoveaTooltip>(tooltip).message;
    expect(find.text(message), findsNothing);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(5, 5));
    await mouse.moveTo(tester.getCenter(tooltip));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(message), findsOneWidget);

    await mouse.moveTo(const Offset(5, 5));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(message), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });
}
