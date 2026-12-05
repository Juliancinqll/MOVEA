import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:movea/data/firebase_backend.dart';
import 'package:movea/data/local_backend.dart';
import 'package:movea/main.dart';
import 'package:movea/models/promotions.dart';
import 'package:movea/services/api.dart';
import 'package:movea/state/cart_controller.dart';
import 'package:movea/state/promo_controller.dart';
import 'package:movea/state/ui_controller.dart';
import 'package:movea/theme/app_theme.dart';
import 'package:movea/widgets/admin_promotions_panel.dart';
import 'package:movea/widgets/common.dart';
import 'package:movea/widgets/promo_card.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_auth_backend_test.dart' show FakeAuth, FakeUser;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  AppText.useGoogleFonts = false;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('el panel edita precio, descuento y tarjeta, y lo guarda en Firestore', (tester) async {
    tester.view.physicalSize = const Size(1200, 5000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final db = FakeFirebaseFirestore();
    final auth = FakeAuth()..currentUser = FakeUser('admin', 'admin@example.com');
    await db.doc('users/admin').set(
        {'email': 'admin@example.com', 'display_name': 'Admin', 'role': 'admin', 'created_at': Timestamp.now()});
    final backend = FirebaseBackend(auth: auth, firestore: db);
    await tester.runAsync(backend.init);
    Api.backend = backend;
    final promo = PromoController();

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: promo),
        ChangeNotifierProvider(create: (_) => UiController()),
      ],
      child: const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: AdminPromotionsPanel()))),
    ));
    await settle(tester);

    // Valores iniciales y vista previa.
    expect(find.textContaining('El primer mes del plan mensual costará S/ 14.95 y luego S/ 29.90 al mes'), findsOneWidget);
    expect(find.byType(PromoCard), findsNWidgets(2));

    // Precio 80, descuento 25% → primer mes S/ 60.00.
    await tester.enterText(find.byType(TextField).at(0), '80');
    await tester.enterText(find.byType(TextField).at(2), '25');
    await tester.pump();
    expect(find.textContaining('El primer mes del plan mensual costará S/ 60.00 y luego S/ 80.00 al mes'), findsOneWidget);

    // Título de la primera tarjeta.
    await tester.enterText(find.byType(TextField).at(3), 'CLASE DE\nBIENVENIDA');
    await tester.pump();
    expect(find.text('CLASE DE\nBIENVENIDA'), findsNWidgets(2)); // el campo y la vista previa en vivo

    await tester.ensureVisible(find.text('Guardar promociones'));
    await tester.tap(find.text('Guardar promociones'));
    await settle(tester);

    final doc = (await db.doc('settings/promotions').get()).data()!;
    expect(doc['monthly_price_cents'], 8000);
    expect(doc['first_month_percent_off'], 25);
    expect(doc['first_month_cents'], 6000);
    expect(doc['card1_title'], 'CLASE DE\nBIENVENIDA');
    expect(promo.settings.firstMonthCents, 6000); // se aplica al instante en la app

    // Un dato inválido no se guarda y muestra el motivo.
    await tester.enterText(find.byType(TextField).at(2), '150');
    await tester.pump();
    await tester.ensureVisible(find.text('Guardar promociones'));
    await tester.tap(find.text('Guardar promociones'));
    await settle(tester);
    expect(find.textContaining('El descuento va de 0 a 100%'), findsOneWidget);
    expect((await db.doc('settings/promotions').get()).data()!['first_month_percent_off'], 25);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(backend.dispose);
    await tester.runAsync(auth.events.close);
  });

  testWidgets('la página de inicio refleja las tarjetas editadas y oculta las apagadas', (tester) async {
    tester.view.physicalSize = const Size(1440, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final backend = LocalBackend();
    await tester.runAsync(() async {
      await backend.init();
      await backend.signIn('admin@movea.dance', 'admin123');
      await backend.fetchCourses();
    });
    Api.backend = backend;
    await tester.pumpWidget(MultiProvider(providers: appProviders(backend, CartController()), child: const MoveaApp()));
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/');
    await settle(tester);
    expect(find.textContaining('PRIMERA'), findsWidgets);
    expect(find.textContaining('DESCUENTO'), findsWidgets);

    final promo = tester.element(find.byType(Scaffold).first).read<PromoController>();
    final d = PromoSettings.defaults;
    await tester.runAsync(() => promo.save(d.copyWith(
          monthlyPriceCents: 10000,
          firstMonthPercentOff: 30,
          freeCard: d.freeCard.copyWith(enabled: false),
          monthCard: d.monthCard.copyWith(title: 'OFERTA\nDE VERANO', text: 'Solo {precio} el primer mes.'),
        )));
    await settle(tester);

    expect(find.text('OFERTA\nDE VERANO'), findsOneWidget);
    expect(find.text('Solo S/ 70.00 el primer mes.'), findsOneWidget); // {precio} = 100 − 30%
    expect(find.textContaining('PRIMERA'), findsNothing); // tarjeta apagada

    await tester.pumpWidget(const SizedBox());
  });
}
