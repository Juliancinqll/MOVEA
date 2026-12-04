import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movea/data/firebase_backend.dart';
import 'package:movea/services/api.dart';
import 'package:movea/theme/app_theme.dart';
import 'package:movea/widgets/admin_payments_panel.dart';
import 'package:movea/widgets/common.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_auth_backend_test.dart' show FakeAuth, FakeUser;

/// El panel Administración → Pagos, usado como lo haría una administradora.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  AppText.useGoogleFonts = false;

  testWidgets('activar y cancelar una suscripción desde el panel', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final db = FakeFirebaseFirestore();
    final auth = FakeAuth()..currentUser = FakeUser('admin', 'admin@example.com');
    await db.doc('users/admin').set(
        {'email': 'admin@example.com', 'display_name': 'Admin', 'role': 'admin', 'created_at': Timestamp.now()});
    await db.doc('users/ana').set(
        {'email': 'ana@example.com', 'display_name': 'Ana', 'role': 'student', 'created_at': Timestamp.now()});
    await db.doc('users/ana/purchases/p1').set({
      'total_cents': 1900,
      'status': 'completed',
      'created_at': Timestamp.now(),
      'items': [
        {'item_type': 'course', 'course_id': 'c', 'price_cents': 1900}
      ]
    });
    final backend = FirebaseBackend(auth: auth, firestore: db);
    await tester.runAsync(backend.init);
    Api.backend = backend;

    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: AdminPaymentsPanel()))));
    await settle();

    expect(find.text('ana@example.com'), findsOneWidget);
    expect(find.text('Sin suscripción'), findsOneWidget);
    expect(find.textContaining('1 compra'), findsOneWidget);

    await tester.tap(find.text('Activar'));
    await settle();
    await tester.tap(find.widgetWithText(MoveaButton, 'Activar'));
    await settle();
    expect(find.textContaining('Activa hasta'), findsOneWidget);
    expect(find.text('Cancelar'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await settle();
    await tester.tap(find.widgetWithText(MoveaButton, 'Cancelar suscripción'));
    await settle();
    expect(find.textContaining('Vencida'), findsOneWidget);

    await tester.tap(find.text('Compras'));
    await settle();
    expect(find.text('S/ 19.00'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(backend.dispose);
    await tester.runAsync(auth.events.close);
  });
}
