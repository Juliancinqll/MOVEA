import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:movea/data/local_backend.dart';
import 'package:movea/models/models.dart';
import 'package:movea/models/promotions.dart';
import 'package:shared_preferences/shared_preferences.dart';

const ballet = '00000000-0000-0000-0000-000000000011';
const flexibilidad = '00000000-0000-0000-0000-000000000016';
const packIniciacion = '00000000-0000-0000-0000-000000000021';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late LocalBackend backend;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    backend = LocalBackend();
    await backend.init();
  });

  test('catálogo cargado desde assets', () async {
    final courses = await backend.fetchCourses();
    expect(courses.data.length, 6);
    expect(courses.data.first.instructor?.name, 'Laura Vega');
    expect((await backend.fetchFeaturedCourses()).data.length, 3);
    final detail = await backend.fetchCourseDetail(ballet);
    expect(detail.data.$2.length, 3);
    expect((await backend.fetchPackages()).data.first.courses.length, 2);
  });

  test('login con cuentas demo y error con contraseña incorrecta', () async {
    expect(await backend.signIn('alumno@movea.dance', 'mal'), 'Invalid login credentials');
    expect(await backend.signIn('admin@movea.dance', 'admin123'), isNull);
    expect(backend.currentUser?.isAdmin, isTrue);
  });

  test('checkout: compra curso, luego el paquete solo cobra lo que falta', () async {
    await backend.signUp('nueva@movea.dance', 'nueva123', 'Nueva');

    final r1 = await backend.checkout([
      const CartItem(itemType: 'course', itemId: ballet, title: 'Ballet', priceCents: 1900),
    ]);
    expect(r1.data.message, isNull);
    expect(r1.data.totalCents, 0); // primera compra: curso gratis

    final r2 = await backend.checkout([
      const CartItem(itemType: 'package', itemId: packIniciacion, title: 'Pack', priceCents: 2900),
    ]);
    expect(r2.data.enrolledCourseIds, [flexibilidad]);

    final r3 = await backend.checkout([
      const CartItem(itemType: 'package', itemId: packIniciacion, title: 'Pack', priceCents: 2900),
    ]);
    expect(r3.data.message, isNotNull); // ya tiene todo

    expect((await backend.fetchEnrolledCourseIds()).data.toSet(), {ballet, flexibilidad});
    expect((await backend.fetchPurchases()).data.length, 2);
  });

  test('promo: el curso gratis es solo de la primera compra', () async {
    await backend.signUp('promo@movea.dance', 'promo1234', 'Promo');
    expect((await backend.isFirstPurchaseEligible()).data, isTrue);
    await backend.checkout([
      const CartItem(itemType: 'course', itemId: ballet, title: 'Ballet', priceCents: 1900),
    ]);
    expect((await backend.isFirstPurchaseEligible()).data, isFalse);
    final r = await backend.checkout([
      const CartItem(itemType: 'course', itemId: flexibilidad, title: 'Flex', priceCents: 1),
    ]);
    expect(r.data.totalCents, greaterThan(0));
  });

  test('CartPricing: primer curso (no paquete) sin comprar sale gratis', () {
    const items = [
      CartItem(itemType: 'package', itemId: 'p', title: 'P', priceCents: 3000),
      CartItem(itemType: 'course', itemId: 'a', title: 'A', priceCents: 2000),
      CartItem(itemType: 'course', itemId: 'b', title: 'B', priceCents: 1000),
    ];
    final p = CartPricing.compute(items, firstFreeEligible: true);
    expect(p.freeCourseId, 'a');
    expect(p.totalCents, 4000);
    expect(CartPricing.compute(items, firstFreeEligible: true, owns: (id) => id == 'a').freeCourseId, 'b');
    expect(CartPricing.compute(items, firstFreeEligible: false).totalCents, 6000);
  });

  test('suscripción: primer mes con descuento, luego precio completo', () async {
    await backend.signUp('sub@movea.dance', 'sub12345', 'Sub');
    expect((await backend.fetchSubscription()).data, isNull);
    expect(await backend.subscribe(), isNull);
    var sub = (await backend.fetchSubscription()).data!;
    expect(sub.isActive, isTrue);
    expect(sub.paidCents, Promotions.firstMonthCents);
    expect(await backend.cancelSubscription(), isNull);
    expect((await backend.fetchSubscription()).data!.canceled, isTrue);
    expect(await backend.subscribe(), isNull);
    sub = (await backend.fetchSubscription()).data!;
    expect(sub.paidCents, Promotions.monthlyPlanCents);
  });

  test('Movea Plus: precio propio, sin descuento de primer mes, y el descuento ya no vuelve', () async {
    await backend.signUp('plus@movea.dance', 'plus12345', 'Plus');
    expect(await backend.subscribe(plan: 'vip'), isNotNull); // plan inventado
    expect(await backend.subscribe(plan: SubscriptionPlan.plus), isNull);
    var sub = (await backend.fetchSubscription()).data!;
    expect(sub.plan, SubscriptionPlan.plus);
    expect(sub.paidCents, Promotions.plusPlanCents);
    expect(sub.firstMonthDiscount, isFalse);
    expect(await backend.subscribe(), isNotNull); // ya tiene un plan activo
    expect(await backend.cancelSubscription(), isNull);
    expect((await backend.fetchSubscription()).data!.plan, SubscriptionPlan.plus);
    expect(await backend.subscribe(), isNull); // cambia al mensual: precio completo, sin descuento
    sub = (await backend.fetchSubscription()).data!;
    expect(sub.plan, SubscriptionPlan.monthly);
    expect(sub.paidCents, Promotions.monthlyPlanCents);
  });

  test('promociones configurables: solo admin guarda, la suscripción usa el precio nuevo', () async {
    await backend.signUp('cfg@movea.dance', 'cfg12345', 'Cfg');
    final custom = PromoSettings.defaults.copyWith(monthlyPriceCents: 8000, firstMonthPercentOff: 50);
    expect(await backend.savePromoSettings(custom), isNotNull); // alumna: no puede
    await backend.signIn('admin@movea.dance', 'admin123');
    expect(await backend.savePromoSettings(custom), isNull);
    expect((await backend.fetchPromoSettings()).data.firstMonthCents, 4000);
    await backend.signIn('alumno@movea.dance', 'alumno123');
    expect(await backend.subscribe(), isNull);
    expect((await backend.fetchSubscription()).data!.paidCents, 4000);
  });

  test('progreso de lecciones', () async {
    await backend.signIn('alumno@movea.dance', 'alumno123');
    await backend.upsertProgress('l1', true, 42);
    final p = (await backend.fetchLessonProgress()).data['l1']!;
    expect(p.completed, isTrue);
    expect(p.positionSeconds, 42);
  });

  test('datos demo: la alumna ya tiene Ballet Inicial con progreso', () async {
    await backend.signIn('alumno@movea.dance', 'alumno123');
    expect((await backend.fetchEnrolledCourseIds()).data, [ballet]);
    final progress = (await backend.fetchLessonProgress()).data;
    expect(progress.values.where((p) => p.completed).length, 2);
    expect(progress.values.every((p) => p.updatedAt != null), isTrue);
  });

  test('perfil: nombre, foto, correo y contraseña', () async {
    await backend.signIn('alumno@movea.dance', 'alumno123');
    expect(await backend.updateProfile(displayName: 'Ana'), isNull);
    expect(backend.currentUser?.displayName, 'Ana');
    expect(await backend.updateProfile(avatarBytes: Uint8List.fromList([1, 2, 3])), isNull);
    expect(backend.currentUser?.avatarUrl, startsWith('data:image/'));

    expect(await backend.changePassword('mal', 'nueva123'), isNotNull);
    expect(await backend.changePassword('alumno123', 'nueva123'), isNull);
    expect(await backend.changeEmail('ana@movea.dance', 'nueva123'), isNull);

    await backend.signOut();
    expect(await backend.signIn('alumno@movea.dance', 'nueva123'), isNotNull);
    expect(await backend.signIn('ana@movea.dance', 'nueva123'), isNull);
    expect((await backend.fetchEnrolledCourseIds()).data, [ballet]); // conserva sus compras
  });

  test('admin: una alumna no puede editar contenido', () async {
    await backend.signIn('alumno@movea.dance', 'alumno123');
    final denied = await backend.saveInstructor(const Instructor(id: '', name: 'X'));
    expect(denied.hasError, isTrue);
  });

  test('admin: CRUD de curso, módulos, clases y paquete, con borrado en cascada', () async {
    await backend.signIn('admin@movea.dance', 'admin123');
    final ins = await backend.saveInstructor(const Instructor(id: '', name: 'Nueva Profe'));
    final course = await backend.saveCourse(
        Course(id: '', title: 'Salsa', style: 'Salsa', level: 'Para empezar', priceCents: 1500, instructorId: ins.data));
    final mod = await backend.saveModule(CourseModule(id: '', courseId: course.data, title: 'Básicos'));
    await backend.saveLesson(Lesson(id: '', moduleId: mod.data, title: 'Paso 1', durationSeconds: 300, isFreeSample: true));
    await backend.saveLesson(Lesson(id: '', moduleId: mod.data, title: 'Paso 2', durationSeconds: 200));

    final detail = await backend.fetchCourseDetail(course.data);
    expect(detail.data.$1?.instructor?.name, 'Nueva Profe');
    expect(detail.data.$2.single.lessons.map((l) => l.title), ['Paso 1', 'Paso 2']);

    final pkg = await backend.savePackage(
        const CoursePackage(id: '', title: 'Pack Latino', priceCents: 2500), [course.data, ballet]);
    expect((await backend.fetchPackages()).data.firstWhere((p) => p.id == pkg.data).courses.length, 2);

    expect(await backend.deleteCourse(course.data), isNull);
    expect((await backend.fetchCourseDetail(course.data)).hasError, isTrue);
    expect((await backend.fetchPackages()).data.firstWhere((p) => p.id == pkg.data).courses.length, 1);

    // Los cambios persisten: una instancia nueva del backend los ve.
    final again = LocalBackend();
    await again.init();
    expect((await again.fetchInstructors()).data.any((i) => i.name == 'Nueva Profe'), isTrue);
  });
}
