import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movea/data/local_backend.dart';
import 'package:movea/services/api.dart';
import 'package:movea/theme/app_theme.dart';
import 'package:movea/widgets/admin_product_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  AppText.useGoogleFonts = false;

  testWidgets('el admin crea un producto con foto, tallas y stock desde el formulario', (tester) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final backend = LocalBackend();
    await tester.runAsync(() async {
      await backend.init();
      await backend.signIn('admin@movea.dance', 'admin123');
    });
    Api.backend = backend;

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showDialog<bool>(context: context, builder: (_) => const AdminProductDialog()),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    // Sin nombre no se guarda.
    await tester.tap(find.text('Guardar'));
    await tester.pump();
    expect((await tester.runAsync(backend.fetchProducts))!.data, isEmpty);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Calentadores');
    await tester.enterText(fields.at(2), '45.50');
    // Foto por enlace.
    await tester.enterText(find.widgetWithText(TextField, 'O pega el enlace de una foto (https://…)').first, 'https://example.com/foto.jpg');
    await tester.tap(find.text('Agregar'));
    await tester.pump();
    // Stock de la primera talla (S) = 7.
    await tester.enterText(find.widgetWithText(TextField, 'Stock').first, '7');
    await tester.tap(find.text('Guardar'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    final saved = (await tester.runAsync(backend.fetchProducts))!.data.single;
    expect(saved.name, 'Calentadores');
    expect(saved.priceCents, 4550);
    expect(saved.images, ['https://example.com/foto.jpg']);
    expect(saved.sizes, ['S', 'M', 'L']);
    expect(saved.stockOf('S'), 7);
    expect(saved.stockOf('M'), 0);
  });
}
