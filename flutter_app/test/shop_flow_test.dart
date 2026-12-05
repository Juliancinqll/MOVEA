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

/// La tienda como la vive una alumna: ver producto, elegir talla, carrito, envío y pago.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  AppText.useGoogleFonts = false;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  void go(WidgetTester tester, String route) =>
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(route);

  testWidgets('comprar una prenda: talla, cantidad, datos de envío, stock y pedido', (tester) async {
    tester.view.physicalSize = const Size(1440, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final backend = LocalBackend();
    final cart = CartController();
    late String productId;
    await tester.runAsync(() async {
      await backend.init();
      await backend.signIn('admin@movea.dance', 'admin123');
      productId = (await backend.saveProduct(const Product(
        id: '',
        name: 'Camiseta Móvea',
        description: 'Algodón peinado',
        priceCents: 5990,
        sizes: ['S', 'M', 'L'],
        stock: {'S': 0, 'M': 4, 'L': 2},
      )))
          .data;
      await backend.saveProduct(const Product(id: '', name: 'Borrador secreto', isPublished: false, stock: {'Única': 1}));
      await backend.signIn('alumno@movea.dance', 'alumno123');
      await backend.fetchCourses();
    });
    Api.backend = backend;
    await tester.pumpWidget(MultiProvider(providers: appProviders(backend, cart), child: const MoveaApp()));

    // Tienda: se ve la prenda publicada y no el borrador.
    go(tester, '/shop');
    await settle(tester);
    expect(find.text('Camiseta Móvea'), findsOneWidget);
    expect(find.text('Borrador secreto'), findsNothing);
    expect(find.text('S/ 59.90'), findsOneWidget);

    // Ficha: la talla S está agotada, la M no. Sin talla no se agrega.
    go(tester, '/shop/$productId');
    await settle(tester);
    expect(find.text('Algodón peinado'), findsOneWidget);
    await tester.tap(find.text('Agregar al carrito'));
    await settle(tester);
    expect(cart.items, isEmpty);

    await tester.tap(find.text('M'));
    await settle(tester);
    expect(find.text('4 disponibles'), findsOneWidget);
    await tester.tap(find.text('Agregar al carrito'));
    await settle(tester);
    expect(cart.items.single.variant, 'M');
    expect(cart.hasProducts, isTrue);

    // Carrito: pide datos de envío y no deja pagar sin ellos.
    go(tester, '/cart');
    await settle(tester);
    expect(find.text('Datos de envío'), findsOneWidget);
    expect(find.textContaining('Talla M'), findsWidgets);
    await tester.ensureVisible(find.text('Pagar'));
    await tester.tap(find.text('Pagar'));
    await settle(tester);
    expect(find.textContaining('teléfono de contacto'), findsOneWidget);
    expect((await tester.runAsync(() => backend.fetchProducts()))!.data.first.stockOf('M'), 4); // nada se vendió

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Ana Pérez');
    await tester.enterText(fields.at(1), '999111222');
    await tester.enterText(fields.at(2), 'Av. Lima 123');
    await tester.enterText(fields.at(3), 'Lima');
    await tester.ensureVisible(find.text('Pagar'));
    await tester.tap(find.text('Pagar'));
    await settle(tester);

    final left = (await tester.runAsync(() => backend.fetchProducts()))!.data.firstWhere((p) => p.id == productId);
    expect(left.stockOf('M'), 3); // se compró 1 unidad de las 4
    expect(cart.items, isEmpty);
    final purchases = (await tester.runAsync(() => backend.fetchPurchases()))!.data;
    final order = purchases.firstWhere((p) => p.shipping != null);
    expect(order.shipping!.city, 'Lima');
    expect(order.items.single.name, 'Camiseta Móvea');
    expect(order.items.single.variant, 'M');

    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('el inicio muestra la sección de tienda con los productos publicados', (tester) async {
    tester.view.physicalSize = const Size(1440, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final backend = LocalBackend();
    await tester.runAsync(() async {
      await backend.init();
      await backend.signIn('admin@movea.dance', 'admin123');
      await backend.saveProduct(const Product(
          id: '', name: 'Camiseta Móvea', priceCents: 5990, sizes: ['S', 'M'], stock: {'S': 1, 'M': 2}));
      await backend.saveProduct(const Product(id: '', name: 'Borrador secreto', isPublished: false, stock: {'Única': 1}));
      await backend.signIn('alumno@movea.dance', 'alumno123');
    });
    Api.backend = backend;
    await tester.pumpWidget(
        MultiProvider(providers: appProviders(backend, CartController()), child: const MoveaApp()));
    go(tester, '/');
    await settle(tester);
    expect(find.text('04 / ROPA Y ACCESORIOS'), findsOneWidget);
    expect(find.text('Camiseta Móvea'), findsOneWidget);
    expect(find.text('Borrador secreto'), findsNothing);
    expect(find.text('S/ 59.90'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
