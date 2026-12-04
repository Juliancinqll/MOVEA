import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:movea/data/local_backend.dart';
import 'package:movea/main.dart';
import 'package:movea/services/api.dart';
import 'package:movea/state/cart_controller.dart';
import 'package:movea/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Renderiza cada pantalla en escritorio, tablet y móvil y falla si hay
/// errores de layout (desbordes, restricciones inválidas, excepciones de build).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  AppText.useGoogleFonts = false;

  const ballet = '00000000-0000-0000-0000-000000000011';
  const student = ('alumno@movea.dance', 'alumno123');
  const admin = ('admin@movea.dance', 'admin123');

  const sizes = {'escritorio': Size(1440, 900), 'tablet': Size(900, 1100), 'movil': Size(390, 844)};
  const routes = [
    ('/', student),
    ('/catalog', student),
    ('/course/$ballet', student),
    ('/auth', student),
    ('/cart', student),
    ('/subscription', student),
    ('/shop', student),
    ('/shop/nada', student),
    ('/my-courses', student),
    ('/profile', student),
    ('/learn/$ballet', student),
    ('/admin', admin),
    ('/admin/course/$ballet', admin),
    ('/admin/course/new', admin),
  ];

  for (final entry in sizes.entries) {
    for (final (route, (email, password)) in routes) {
      testWidgets('$route (${entry.key})', (tester) async {
        tester.view.physicalSize = entry.value;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues({});
        final backend = LocalBackend();
        await tester.runAsync(() async {
          await backend.init();
          await backend.signIn(email, password);
          await backend.fetchCourses(); // precarga el catálogo
        });
        Api.backend = backend;

        await tester.pumpWidget(MultiProvider(
          providers: appProviders(backend, CartController()),
          child: const MoveaApp(),
        ));

        final errors = <FlutterErrorDetails>[];
        final originalOnError = FlutterError.onError;
        FlutterError.onError = errors.add;

        GoRouter.of(tester.element(find.byType(Scaffold).first)).go(route);
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
          await tester.pump(const Duration(milliseconds: 100));
        }

        // Desmonta para cancelar animaciones infinitas (marquee).
        await tester.pumpWidget(const SizedBox());
        FlutterError.onError = originalOnError;

        if (errors.isNotEmpty) {
          fail(errors.take(3).map((e) {
            final text = e.toString();
            final loc = RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch(text)?.group(0) ?? '?';
            return '${e.exceptionAsString().split('\n').first}  @ $loc';
          }).join('\n'));
        }
      });
    }
  }
}
