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

/// Flujo real de login: rellenar con el botón demo, escribir e iniciar sesión,
/// y llegar a Inicio sin errores (reproduce el fallo "_owner != null").
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  AppText.useGoogleFonts = false;

  for (final size in const [Size(1440, 900), Size(390, 844)]) {
    testWidgets('login con cuenta demo sin errores (${size.width.toInt()}px)', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final backend = LocalBackend();
      await tester.runAsync(() async {
        await backend.init();
        await backend.fetchCourses();
      });
      Api.backend = backend;

      await tester.pumpWidget(MultiProvider(providers: appProviders(backend, CartController()), child: const MoveaApp()));

      final errors = <FlutterErrorDetails>[];
      final originalOnError = FlutterError.onError;
      FlutterError.onError = errors.add;

      Future<void> settle() async {
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/auth');
      await settle();

      // Escribir a mano en el correo y luego usar el botón demo.
      await tester.enterText(find.byType(TextFormField).first, 'algo@movea.dance');
      await settle();
      await tester.ensureVisible(find.text('Alumna'));
      await tester.tap(find.text('Alumna'));
      await settle();

      final submit = find.widgetWithText(MoveaButton, 'Iniciar sesión');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await settle();

      final location = GoRouter.of(tester.element(find.byType(Scaffold).first)).state.uri.toString();

      await tester.pumpWidget(const SizedBox());
      FlutterError.onError = originalOnError;

      expect(errors.map((e) => e.exceptionAsString().split('\n').first).toList(), isEmpty);
      expect(backend.currentUser?.email, 'alumno@movea.dance');
      expect(location, '/');
    });
  }
}
