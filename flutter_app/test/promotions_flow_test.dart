import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:movea/data/local_backend.dart';
import 'package:movea/main.dart';
import 'package:movea/models/models.dart';
import 'package:movea/services/api.dart';
import 'package:movea/state/cart_controller.dart';
import 'package:movea/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Recorre las promociones como lo haría una alumna nueva, en pantalla.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  AppText.useGoogleFonts = false;

  const ballet = '00000000-0000-0000-0000-000000000011';

  Future<(CartController, LocalBackend)> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final backend = LocalBackend();
    final cart = CartController();
    await tester.runAsync(() async {
      await backend.init();
      await backend.signUp('nueva@movea.dance', 'nueva1234', 'Nueva');
      await backend.fetchCourses();
    });
    Api.backend = backend;
    await tester.pumpWidget(MultiProvider(providers: appProviders(backend, cart), child: const MoveaApp()));
    return (cart, backend);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  void go(WidgetTester tester, String route) =>
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(route);

  testWidgets('inicio muestra las dos promociones', (tester) async {
    await boot(tester);
    go(tester, '/');
    await settle(tester);
    expect(find.textContaining('PRIMERA'), findsWidgets);
    expect(find.textContaining('DESCUENTO'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('carrito: la primera compra muestra el curso gratis y total 0', (tester) async {
    final (cart, _) = await boot(tester);
    cart.addItem(const CartItem(itemType: 'course', itemId: ballet, title: 'Ballet', priceCents: 1900));
    go(tester, '/cart');
    await settle(tester);
    expect(find.text('Primera clase gratis'), findsOneWidget);
    expect(find.text('−S/ 19.00'), findsOneWidget);
    expect(find.text('S/ 0.00'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('suscripción: primer mes con descuento, suscribir y cancelar', (tester) async {
    await boot(tester);
    go(tester, '/subscription');
    await settle(tester);
    expect(find.text('S/ 24.50'), findsOneWidget);
    expect(find.textContaining('Luego S/ 49.00'), findsOneWidget);

    await tester.tap(find.text('Suscribirme'));
    await settle(tester);
    expect(find.textContaining('Suscripción activa. Vence'), findsOneWidget);

    await tester.tap(find.text('Cancelar suscripción'));
    await settle(tester);
    expect(find.textContaining('Cancelada. Tienes acceso hasta'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
