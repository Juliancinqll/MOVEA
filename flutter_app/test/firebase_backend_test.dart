import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movea/data/firebase_backend.dart';
import 'package:movea/models/models.dart';
import 'package:movea/models/promotions.dart';
import 'package:movea/utils/video_url.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_auth_backend_test.dart' show FakeAuth, FakeUser;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeFirebaseFirestore db;
  late FakeAuth auth;
  late FirebaseBackend backend;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = FakeFirebaseFirestore();
    auth = FakeAuth()..currentUser = FakeUser('admin', 'admin@example.com');
    await db.doc('users/admin').set({
      'email': 'admin@example.com',
      'display_name': 'Admin',
      'role': 'admin',
      'created_at': Timestamp.now()
    });
    backend = FirebaseBackend(auth: auth, firestore: db);
    await backend.init();
  });
  tearDown(() async {
    await backend.dispose();
    await auth.events.close();
  });

  test('restores role from Firestore and reacts to role revocation', () async {
    expect(backend.currentUser?.isAdmin, isTrue);
    await db.doc('users/admin').update({'role': 'student'});
    await Future<void>.delayed(Duration.zero);
    expect(backend.currentUser?.isAdmin, isFalse);
    expect(
        (await backend.saveCourse(const Course(id: '', title: 'Denied')))
            .hasError,
        isTrue);
  });

  test('new registrations have an own student profile', () async {
    await backend.signOut();
    expect(await backend.signUp('student@example.com', 'password123', 'Ana'),
        isNull);
    final profile = await db.doc('users/firebase-student@example.com').get();
    expect(profile.data()?['role'], 'student');
    expect(profile.data()?['display_name'], 'Ana');
    expect(backend.currentUser?.isAdmin, isFalse);
    expect(backend.manualEnrollment, isTrue);
  });

  test('seed is repeatable and existing catalog edits are preserved', () async {
    expect(await backend.importDemoCatalog(), isNull);
    final courses = await backend.fetchCourses();
    expect(courses.data.length, 6);
    expect(courses.data.every((c) => !c.isPublished), isTrue);
    final id = courses.data.first.id;
    await db
        .doc('courses/$id')
        .update({'title': 'My own title', 'is_published': true});
    expect(await backend.importDemoCatalog(), isNull);
    expect(
        (await db.doc('courses/$id').get()).data()?['title'], 'My own title');
    final lessons = await db.collection('lessons').get();
    expect(
        lessons.docs.every((d) => !d.data().containsKey('video_url')), isTrue);
    expect((await db.collection('lesson_videos').get()).docs.length,
        lessons.docs.length);
  });

  Future<void> createCourse() async {
    expect(
        (await backend.saveCourse(const Course(id: 'course', title: 'Ballet')))
            .hasError,
        isFalse);
    expect(
        (await backend.saveModule(const CourseModule(
                id: 'module', courseId: 'course', title: 'Start')))
            .hasError,
        isFalse);
    expect(
        (await backend.saveLesson(const Lesson(
                id: 'lesson',
                moduleId: 'module',
                title: 'Class',
                videoUrl: 'https://youtu.be/abcdefghijk')))
            .hasError,
        isFalse);
    await db.doc('users/student').set({
      'email': 'student@example.com',
      'display_name': 'Student',
      'role': 'student',
      'created_at': Timestamp.now()
    });
  }

  test(
      'admin creates separate video records and deletes related catalog atomically',
      () async {
    await createCourse();
    expect(
        (await db.doc('lessons/lesson').get()).data()!.containsKey('video_url'),
        isFalse);
    final detail = await backend.fetchCourseDetail('course');
    expect(detail.data.$2.first.lessons.first.videoUrl,
        'https://youtu.be/abcdefghijk');
    await backend.savePackage(
        const CoursePackage(id: 'pack', title: 'Pack'), ['course']);
    expect(await backend.deleteCourse('course'), isNull);
    expect((await db.doc('courses/course').get()).exists, isFalse);
    expect((await db.doc('modules/module').get()).exists, isFalse);
    expect((await db.doc('lessons/lesson').get()).exists, isFalse);
    expect((await db.doc('lesson_videos/lesson').get()).exists, isFalse);
    expect(
        (await db.doc('packages/pack').get()).data()?['course_ids'], isEmpty);
  });

  test(
      'manual enrollment controls video access across sessions and can be revoked',
      () async {
    await createCourse();
    expect(await backend.setCourseAccess('student', 'course', true), isNull);
    await backend.dispose();
    auth.currentUser = FakeUser('student', 'student@example.com');
    backend = FirebaseBackend(auth: auth, firestore: db);
    await backend.init();
    expect((await backend.fetchEnrolledCourseIds()).data, ['course']);
    expect(
        (await backend.fetchCourseDetail('course'))
            .data
            .$2
            .first
            .lessons
            .first
            .videoUrl,
        isNotNull);
    expect(await backend.upsertProgress('lesson', true, 42), isNull);
    expect((await backend.fetchLessonProgress()).data['lesson']?.completed,
        isTrue);
    await db.doc('users/student/enrollments/course').update({'active': false});
    expect((await backend.fetchEnrolledCourseIds()).data, isEmpty);
    expect(
        (await backend.fetchCourseDetail('course'))
            .data
            .$2
            .first
            .lessons
            .first
            .videoUrl,
        isNull);
    expect(await backend.setCourseAccess('student', 'course', true), isNotNull);
  });

  test('checkout is simulated: grants access and records the purchase', () async {
    await createCourse();
    await db.doc('courses/course').update({'price_cents': 4500});
    await backend.dispose();
    auth.currentUser = FakeUser('student', 'student@example.com');
    backend = FirebaseBackend(auth: auth, firestore: db);
    await backend.init();
    await db.doc('users/student/requests/course').set({'status': 'pending'});
    final result = await backend.checkout([
      // El precio del carrito se ignora: manda el del catálogo.
      const CartItem(
          itemType: 'course', itemId: 'course', title: 'Forged', priceCents: 1)
    ]);
    expect(result.hasError, isFalse);
    expect(result.data.purchaseId, isNotNull);
    // Primera compra: el primer curso sale gratis.
    expect(result.data.totalCents, 0);
    expect(result.data.enrolledCourseIds, ['course']);
    expect((await db.doc('users/student/enrollments/course').get()).data()?['active'], isTrue);
    expect((await db.doc('users/student/requests/course').get()).exists, isFalse);
    final purchases = (await db.collection('users/student/purchases').get()).docs;
    expect(purchases.single.data()['total_cents'], 0);
    expect((purchases.single.data()['items'] as List).single['promo'], 'first_free');
    expect((await backend.fetchEnrolledCourseIds()).data, ['course']);
    // Comprar de nuevo lo mismo no duplica nada.
    final again = await backend.checkout([
      const CartItem(itemType: 'course', itemId: 'course', title: 'x', priceCents: 1)
    ]);
    expect(again.hasError, isTrue);
    expect((await db.collection('users/student/purchases').get()).docs, hasLength(1));
  });

  test('promo: only the first purchase gets a free course', () async {
    await createCourse();
    await backend.saveCourse(const Course(id: 'second', title: 'Second', priceCents: 3000));
    await db.doc('courses/course').update({'price_cents': 4500});
    await backend.dispose();
    auth.currentUser = FakeUser('student', 'student@example.com');
    backend = FirebaseBackend(auth: auth, firestore: db);
    await backend.init();
    expect((await backend.isFirstPurchaseEligible()).data, isTrue);
    await backend.checkout([
      const CartItem(itemType: 'course', itemId: 'course', title: 'x', priceCents: 1),
      const CartItem(itemType: 'course', itemId: 'second', title: 'y', priceCents: 1),
    ]);
    // Solo el primer curso sale gratis; el segundo se cobra completo.
    final first = (await db.collection('users/student/purchases').get()).docs.single.data();
    expect(first['total_cents'], 3000);
    expect((await backend.isFirstPurchaseEligible()).data, isFalse);
  });

  test('subscription: discounted first month, full price on renewal, grants access', () async {
    await createCourse();
    await backend.dispose();
    auth.currentUser = FakeUser('student', 'student@example.com');
    backend = FirebaseBackend(auth: auth, firestore: db);
    await backend.init();
    expect((await backend.fetchSubscription()).data, isNull);
    expect(await backend.subscribe(), isNull);
    var sub = (await backend.fetchSubscription()).data!;
    expect(sub.isActive, isTrue);
    expect(sub.firstMonthDiscount, isTrue);
    expect(sub.paidCents, Promotions.firstMonthCents);
    expect(await backend.subscribe(), isNotNull); // ya activa
    expect(await backend.cancelSubscription(), isNull);
    sub = (await backend.fetchSubscription()).data!;
    expect(sub.canceled, isTrue);
    expect(sub.isActive, isTrue); // sigue valiendo hasta que termine el periodo
    expect(await backend.subscribe(), isNull); // reactivar
    sub = (await backend.fetchSubscription()).data!;
    expect(sub.firstMonthDiscount, isFalse);
    expect(sub.paidCents, Promotions.monthlyPlanCents);
  });

  test('admin payments: list purchases and subscriptions, activate and cancel', () async {
    for (final id in ['ana', 'luis']) {
      await db.doc('users/$id').set({
        'email': '$id@example.com', 'display_name': id, 'role': 'student', 'created_at': Timestamp.now()});
    }
    await db.doc('users/ana/purchases/p1').set({
      'total_cents': 1900, 'status': 'completed', 'created_at': Timestamp.now(),
      'items': [{'item_type': 'course', 'course_id': 'c', 'price_cents': 1900}]});
    await db.doc('users/luis/purchases/p2').set({
      'total_cents': 0, 'status': 'completed', 'created_at': Timestamp.fromDate(DateTime(2020)),
      'items': [{'item_type': 'course', 'course_id': 'c', 'price_cents': 0, 'promo': 'first_free'}]});

    final purchases = (await backend.fetchAllPurchases()).data;
    expect(purchases.map((p) => p.student.email), ['ana@example.com', 'luis@example.com']); // más reciente primero
    expect(purchases.first.purchase.totalCents, 1900);

    var subs = (await backend.fetchAllSubscriptions()).data;
    expect(subs.firstWhere((r) => r.student.id == 'ana').subscription, isNull);

    expect(await backend.setSubscriptionAccess('ana', true), isNull);
    subs = (await backend.fetchAllSubscriptions()).data;
    final ana = subs.firstWhere((r) => r.student.id == 'ana').subscription!;
    expect(ana.isActive, isTrue);
    expect(ana.canceled, isFalse);
    expect(ana.paidCents, 0);
    expect((await db.doc('users/ana/subscription/current').get()).data()?['updated_by'], 'admin');

    expect(await backend.setSubscriptionAccess('ana', false), isNull);
    final canceled = (await backend.fetchAllSubscriptions()).data.firstWhere((r) => r.student.id == 'ana').subscription!;
    expect(canceled.canceled, isTrue);
    expect(canceled.isActive, isFalse); // el admin corta el acceso al instante

    expect(await backend.setSubscriptionAccess('nadie', true), isNotNull);
  });

  test('promo settings: defaults, admin saves, visitors read, validation, prices follow', () async {
    expect((await backend.fetchPromoSettings()).data.monthlyPriceCents, Promotions.monthlyPlanCents); // sin guardar
    final custom = PromoSettings.defaults.copyWith(
      monthlyPriceCents: 6000,
      firstMonthPercentOff: 25,
      monthCard: PromoSettings.defaults.monthCard.copyWith(title: 'OFERTA\nDE VERANO', background: '#112233', enabled: false),
    );
    expect(custom.firstMonthCents, 4500);
    expect(await backend.savePromoSettings(custom), isNull);
    final doc = (await db.doc('settings/promotions').get()).data()!;
    expect(doc['first_month_cents'], 4500);
    expect(doc['updated_by'], 'admin');
    final read = (await backend.fetchPromoSettings()).data;
    expect(read.monthCard.title, 'OFERTA\nDE VERANO');
    expect(read.monthCard.enabled, isFalse);
    expect(read.freeCard.title, PromoSettings.defaults.freeCard.title);

    // Validación: colores, enlace, precio, porcentaje.
    expect(await backend.savePromoSettings(custom.copyWith(firstMonthPercentOff: 101)), isNotNull);
    expect(await backend.savePromoSettings(custom.copyWith(monthlyPriceCents: 5)), isNotNull);
    expect(await backend.savePromoSettings(custom.copyWith(freeCard: custom.freeCard.copyWith(background: 'rojo'))), isNotNull);
    expect(await backend.savePromoSettings(custom.copyWith(freeCard: custom.freeCard.copyWith(link: 'https://x.com'))), isNotNull);
    expect((await backend.fetchPromoSettings()).data.monthlyPriceCents, 6000); // no se pisó

    // Una alumna ve los valores y la suscripción cobra los precios nuevos.
    await backend.dispose();
    auth.currentUser = FakeUser('student', 'student@example.com');
    backend = FirebaseBackend(auth: auth, firestore: db);
    await backend.init();
    expect((await backend.fetchPromoSettings()).data.monthlyPriceCents, 6000);
    expect(await backend.savePromoSettings(custom), isNotNull); // no admin
    expect(await backend.subscribe(), isNull);
    expect((await backend.fetchSubscription()).data!.paidCents, 4500);
  });

  test('promo settings: turning off the free first course', () async {
    await createCourse();
    await db.doc('courses/course').update({'price_cents': 4500});
    expect(await backend.savePromoSettings(PromoSettings.defaults.copyWith(firstFreeEnabled: false)), isNull);
    await backend.dispose();
    auth.currentUser = FakeUser('student', 'student@example.com');
    backend = FirebaseBackend(auth: auth, firestore: db);
    await backend.init();
    expect((await backend.isFirstPurchaseEligible()).data, isFalse);
    final r = await backend.checkout([
      const CartItem(itemType: 'course', itemId: 'course', title: 'x', priceCents: 1),
    ]);
    expect(r.data.totalCents, 4500); // se cobra completo
  });

  const ship = ShippingInfo(name: 'Ana', phone: '999111222', address: 'Av. Lima 123', city: 'Lima');
  Product shirt({bool published = true}) => Product(
        id: '',
        name: 'Camiseta Móvea',
        description: 'Algodón',
        category: 'ropa',
        priceCents: 5990,
        images: const ['https://example.com/a.jpg', 'https://example.com/b.jpg'],
        sizes: const ['S', 'M'],
        stock: const {'S': 2, 'M': 5},
        isPublished: published,
      );

  Future<void> asStudent() async {
    await backend.dispose();
    auth.currentUser = FakeUser('student', 'student@example.com');
    backend = FirebaseBackend(auth: auth, firestore: db);
    await backend.init();
  }

  test('shop: admin saves products with photos and stock; students see only published', () async {
    final id = (await backend.saveProduct(shirt())).data;
    await backend.saveProduct(shirt(published: false));
    expect(id, isNotEmpty);
    expect((await backend.fetchProducts()).data, hasLength(2)); // admin ve borradores

    final stored = (await backend.fetchProduct(id)).data!;
    expect(stored.images, hasLength(2));
    expect(stored.stockOf('M'), 5);
    expect((await db.doc('products/$id/stock/S').get()).data()?['qty'], 2);

    // Editar: quitar la talla S y subir M.
    expect((await backend.saveProduct(stored.copyWith(sizes: ['M'], stock: {'M': 9}))).hasError, isFalse);
    expect((await db.doc('products/$id/stock/S').get()).exists, isFalse);
    expect((await backend.fetchProduct(id)).data!.stockOf('M'), 9);

    // Validaciones.
    expect((await backend.saveProduct(Product(id: '', name: '', sizes: const ['S'], stock: const {'S': 1}))).hasError, isTrue);
    expect((await backend.saveProduct(Product(id: '', name: 'X', sizes: const ['S', 'S'], stock: const {'S': 1}))).hasError, isTrue);
    expect((await backend.saveProduct(Product(id: '', name: 'X', sizes: const ['S'], stock: const {'S': -1}))).hasError, isTrue);

    await asStudent();
    final visible = (await backend.fetchProducts()).data;
    expect(visible, hasLength(1));
    expect(visible.single.isPublished, isTrue);
    expect((await backend.saveProduct(shirt())).hasError, isTrue); // no admin
    expect(await backend.deleteProduct(id), isNotNull);
  });

  test('shop: checkout takes stock, records shipping, promo is not spent by shop-only buys', () async {
    final id = (await backend.saveProduct(shirt())).data;
    await createCourse();
    await db.doc('courses/course').update({'price_cents': 4500});
    await asStudent();
    const line = CartItem(itemType: 'product', itemId: 'x', title: 'x', priceCents: 1, variant: 'M', quantity: 2);

    // Sin datos de envío no se compra.
    var r = await backend.checkout([CartItem(itemType: 'product', itemId: id, title: 'x', priceCents: 1, variant: 'M', quantity: 2)]);
    expect(r.hasError, isTrue);

    r = await backend.checkout(
        [CartItem(itemType: 'product', itemId: id, title: 'x', priceCents: 1, variant: 'M', quantity: 2)],
        shipping: ship);
    expect(r.hasError, isFalse);
    expect(r.data.totalCents, 2 * 5990); // el precio sale del catálogo, no del carrito
    expect((await db.doc('products/$id/stock/M').get()).data()?['qty'], 3);
    final purchase = (await db.collection('users/student/purchases').get()).docs.single.data();
    expect(purchase['shipping']['city'], 'Lima');
    expect((purchase['items'] as List).single['name'], 'Camiseta Móvea');
    expect(line.lineCents, 2);

    // La compra solo de tienda no gasta el curso gratis.
    expect((await backend.isFirstPurchaseEligible()).data, isTrue);
    r = await backend.checkout([
      const CartItem(itemType: 'course', itemId: 'course', title: 'c', priceCents: 1),
      CartItem(itemType: 'product', itemId: id, title: 'x', priceCents: 1, variant: 'S', quantity: 1),
    ], shipping: ship);
    expect(r.hasError, isFalse);
    expect(r.data.totalCents, 5990); // curso gratis + 1 camiseta
    expect((await backend.isFirstPurchaseEligible()).data, isFalse);

    // Sin stock suficiente: no se vende y el stock no cambia.
    r = await backend.checkout(
        [CartItem(itemType: 'product', itemId: id, title: 'x', priceCents: 1, variant: 'S', quantity: 5)],
        shipping: ship);
    expect(r.hasError, isTrue);
    expect(r.error, contains('Sin stock'));
    expect((await db.doc('products/$id/stock/S').get()).data()?['qty'], 1);
    expect((await db.collection('users/student/purchases').get()).docs, hasLength(2));
  });

  test('shop: unpublished products and unknown sizes are refused', () async {
    final draft = (await backend.saveProduct(shirt(published: false))).data;
    final live = (await backend.saveProduct(shirt())).data;
    await asStudent();
    expect(
        (await backend.checkout([CartItem(itemType: 'product', itemId: draft, title: 'x', priceCents: 1, variant: 'M')],
                shipping: ship))
            .hasError,
        isTrue);
    expect(
        (await backend.checkout([CartItem(itemType: 'product', itemId: live, title: 'x', priceCents: 1, variant: 'XXL')],
                shipping: ship))
            .hasError,
        isTrue);
  });

  test('admin payments: students cannot use them', () async {
    await backend.dispose();
    auth.currentUser = FakeUser('student', 'student@example.com');
    backend = FirebaseBackend(auth: auth, firestore: db);
    await backend.init();
    expect((await backend.fetchAllPurchases()).hasError, isTrue);
    expect((await backend.fetchAllSubscriptions()).hasError, isTrue);
    expect(await backend.setSubscriptionAccess('student', true), isNotNull);
  });

  test('checkout refuses unpublished courses and reactivating revoked access', () async {
    await createCourse();
    await backend.saveCourse(const Course(id: 'draft', title: 'Draft', isPublished: false));
    await backend.dispose();
    auth.currentUser = FakeUser('student', 'student@example.com');
    backend = FirebaseBackend(auth: auth, firestore: db);
    await backend.init();
    expect(
        (await backend.checkout([
          const CartItem(itemType: 'course', itemId: 'draft', title: 'Draft', priceCents: 0)
        ]))
            .hasError,
        isTrue);
    await db.doc('users/student/enrollments/course').set({'active': false});
    expect(
        (await backend.checkout([
          const CartItem(itemType: 'course', itemId: 'course', title: 'x', priceCents: 0)
        ]))
            .hasError,
        isTrue);
    expect((await db.doc('users/student/enrollments/course').get()).data()?['active'], isFalse);
  });

  test('published-only catalog excludes drafts for visitors', () async {
    await createCourse();
    await backend.saveCourse(
        const Course(id: 'draft', title: 'Draft', isPublished: false));
    await backend.signOut();
    expect((await backend.fetchCourses()).data.map((c) => c.id), ['course']);
  });

  test('YouTube URL parsing rejects lookalikes and supports standard variants',
      () {
    for (final url in [
      'https://www.youtube.com/watch?v=abcdefghijk&t=20',
      'https://youtu.be/abcdefghijk?si=test',
      'https://www.youtube.com/shorts/abcdefghijk',
      'https://www.youtube-nocookie.com/embed/abcdefghijk'
    ]) {
      expect(youtubeVideoId(url), 'abcdefghijk');
      expect(validateVideoUrl(url), isNull);
    }
    for (final url in [
      'https://youtube.com.evil.test/watch?v=abcdefghijk',
      'javascript:alert(1)',
      'https://youtube.com/watch?v=bad'
    ]) {
      expect(youtubeVideoId(url), isNull);
      expect(validateVideoUrl(url), isNotNull);
    }
    expect(validateVideoUrl('https://example.com/lesson.mp4'), isNull);
  });

  test('Google Drive URL parsing accepts real Drive links and rejects lookalikes', () {
    const id = '1b6WQGhHxRygVVSCvKlz_abc-123';
    for (final url in [
      'https://drive.google.com/file/d/$id/view?usp=sharing',
      'https://drive.google.com/file/d/$id/preview',
      'https://drive.google.com/file/u/0/d/$id/view',
      'https://drive.google.com/open?id=$id',
      'https://drive.google.com/uc?export=download&id=$id',
    ]) {
      expect(driveFileId(url), id, reason: url);
      expect(validateVideoUrl(url), isNull, reason: url);
    }
    for (final url in [
      'https://drive.google.com.evil.test/file/d/$id/view',
      'http://drive.google.com/file/d/$id/view',
      'https://drive.google.com/file/d/short/view',
      'https://drive.google.com/drive/folders/$id',
      'https://example.com/file/d/$id/view',
    ]) {
      expect(driveFileId(url), isNull, reason: url);
      expect(validateVideoUrl(url), isNotNull, reason: url);
    }
    expect(driveEmbedUrl(id), 'https://drive.google.com/file/d/$id/preview');
  });
}
