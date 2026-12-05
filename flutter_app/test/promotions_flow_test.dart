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
    expect(find.text('S/ 14.95'), findsOneWidget);
    expect(find.textContaining('Luego S/ 29.90'), findsOneWidget);

    await tester.tap(find.text('Elegir plan mensual'));
    await settle(tester);
    expect(find.textContaining('Plan mensual activo. Vence'), findsOneWidget);

    await tester.tap(find.text('Cancelar plan'));
    await settle(tester);
    expect(find.textContaining('Plan mensual cancelado. Tienes acceso hasta'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('pagar la primera compra asigna la promoción, avisa y la retira del inicio', (tester) async {
    final (cart, _) = await boot(tester);
    cart.addItem(const CartItem(itemType: 'course', itemId: ballet, title: 'Ballet', priceCents: 1900));
    go(tester, '/cart');
    await settle(tester);
    await tester.tap(find.text('Pagar'));
    await settle(tester);
    expect(find.textContaining('Tu primera clase fue gratis'), findsOneWidget);
    expect(cart.items, isEmpty);
    // Confirmación con acceso directo al curso comprado.
    expect(find.textContaining('Ir a Ballet'), findsOneWidget);
    await tester.tap(find.textContaining('Ir a Ballet'));
    await settle(tester);
    expect(find.textContaining('Compra completada'), findsNothing);

    // Ya gastó la clase gratis: esa tarjeta desaparece, la del primer mes sigue.
    go(tester, '/');
    await settle(tester);
    expect(find.textContaining('PRIMERA'), findsNothing);
    expect(find.textContaining('DESCUENTO'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('suscribirse gasta la promoción del primer mes y retira su tarjeta', (tester) async {
    await boot(tester);
    go(tester, '/subscription');
    await settle(tester);
    await tester.tap(find.text('Elegir plan mensual'));
    await settle(tester);
    expect(find.textContaining('50% de descuento en tu primer mes'), findsOneWidget);

    go(tester, '/');
    await settle(tester);
    expect(find.textContaining('PRIMERA'), findsWidgets);
    expect(find.textContaining('DESCUENTO'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('visita con curso en el carrito ve el aviso de primera compra', (tester) async {
    final (cart, backend) = await boot(tester);
    await tester.runAsync(backend.signOut);
    cart.addItem(const CartItem(itemType: 'course', itemId: ballet, title: 'Ballet', priceCents: 1900));
    go(tester, '/cart');
    await settle(tester);
    expect(find.textContaining('tu primer curso va gratis'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('planes: las tres tarjetas y suscribirse a Movea Plus', (tester) async {
    await boot(tester);
    go(tester, '/subscription');
    await settle(tester);
    expect(find.text('Clase individual'), findsOneWidget);
    expect(find.text('Plan mensual'), findsOneWidget);
    expect(find.text('Movea Plus'), findsOneWidget);
    expect(find.text('S/ 59.90'), findsOneWidget);
    expect(find.text('Primera clase gratis'), findsOneWidget);
    expect(find.textContaining('Descuento en el primer mes'), findsOneWidget);

    await tester.tap(find.text('Elegir Movea Plus'));
    await settle(tester);
    expect(find.textContaining('Movea Plus activo. Vence'), findsOneWidget);
    expect(find.text('Tu plan actual'), findsOneWidget);
    expect(find.text('Ya tienes un plan activo'), findsOneWidget); // el mensual queda bloqueado
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('un curso que ya es suyo se quita solo del carrito y no queda atascado', (tester) async {
    final (cart, backend) = await boot(tester);
    await tester.runAsync(() async {
      await backend.checkout(
          [const CartItem(itemType: 'course', itemId: ballet, title: 'Ballet', priceCents: 1900)]);
    });
    cart.addItem(const CartItem(itemType: 'course', itemId: ballet, title: 'Ballet', priceCents: 1900));
    go(tester, '/cart');
    await settle(tester);
    await tester.tap(find.text('Pagar'));
    await settle(tester);
    expect(cart.items, isEmpty); // no queda el curso en el carrito
    expect(find.textContaining('Ya tienes esos cursos'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
