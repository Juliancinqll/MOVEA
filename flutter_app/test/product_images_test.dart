import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movea/data/bundled_product_images.dart';
import 'package:movea/data/bundled_course_images.dart';
import 'package:movea/widgets/common.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('las 44 fotos y las 9 portadas están empaquetadas y Flutter puede decodificarlas', (tester) async {
    await tester.runAsync(() async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      expect(bundledProductImages, hasLength(44));
      expect(bundledProductImages.values.toSet(), hasLength(44));
      expect(bundledCourseImages, hasLength(9));
      for (final asset in [...bundledProductImages.values, ...bundledCourseImages.values]) {
        expect(manifest.listAssets(), contains(asset), reason: asset);
        final data = await rootBundle.load(asset);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
        final frame = await codec.getNextFrame();
        expect(frame.image.width, greaterThan(0), reason: asset);
        expect(frame.image.height, greaterThan(0), reason: asset);
        frame.image.dispose();
        codec.dispose();
      }
    });
  });

  testWidgets('Gorro LA muestra su foto aunque no haya acceso HTTP a Drive', (tester) async {
    const url = 'https://lh3.googleusercontent.com/d/1595xgxlnBlcvwdOH6J1XBlUFnNHzcUb8=w1200';
    await tester.pumpWidget(const MaterialApp(
      home: Center(child: SizedBox(width: 300, height: 400, child: MoveaImage(url, saturation: 1))),
    ));
    // Widget tests block real HTTP requests. The actual bundled photo must render.
    await tester.runAsync(() => precacheImage(
          AssetImage(bundledProductImages[url]!),
          tester.element(find.byType(MoveaImage)),
        ));
    await tester.pumpAndSettle();
    final rendered = tester.widget<RawImage>(find.byType(RawImage));
    expect(rendered.image, isNotNull);
    expect(rendered.image!.width, greaterThan(0));
    expect(tester.takeException(), isNull);
  });
}
