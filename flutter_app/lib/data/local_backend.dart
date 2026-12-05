import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../models/promotions.dart';
import 'backend.dart';

/// Backend local, sin servidor. Sirve para desarrollar el front mientras
/// no exista el backend real (Firebase).
///
/// - Catálogo: se copia de `assets/data/catalog.json` la primera vez y luego
///   vive en SharedPreferences, así los cambios del panel de admin persisten.
/// - Usuarios, sesión, compras y progreso: SharedPreferences (en web = localStorage).
/// - Las contraseñas se guardan en claro: SOLO DEMO.
class LocalBackend implements Backend {
  LocalBackend({this.enableDemoAuth = true});

  final bool enableDemoAuth;

  @override
  bool get supportsDemoAccounts => enableDemoAuth;

  @override
  bool get supportsGoogleSignIn => false;

  @override
  bool get usesPasswordSignIn => true;

  @override
  Future<String?> signInWithGoogle() async => 'El acceso con Google no está disponible en este modo.';

  @override
  bool get emailChangeRequiresVerification => false;

  @override
  bool get manualEnrollment => false;

  @override
  bool get instantCheckout => true;
  @override
  Future<ApiResult<List<Profile>>> fetchStudents() async => const ApiResult([]);
  @override
  Future<ApiResult<List<String>>> fetchStudentEnrollments(String uid) async => const ApiResult([]);
  @override
  Future<ApiResult<List<String>>> fetchAccessRequests(String uid) async => const ApiResult([]);

  @override
  Future<ApiResult<Subscription?>> fetchStudentSubscription(String uid) async => ApiResult(_readSubscription(uid));
  @override
  Future<String?> setCourseAccess(String uid, String courseId, bool active) async => 'Disponible con Firestore';
  @override
  Future<String?> importDemoCatalog() async => 'Disponible con Firestore';
  @override
  Future<ApiResult<List<StudentPurchase>>> fetchAllPurchases() async => const ApiResult([]);
  @override
  Future<ApiResult<List<StudentSubscription>>> fetchAllSubscriptions() async => const ApiResult([]);
  @override
  Future<String?> setSubscriptionAccess(String uid, bool active) async => 'Disponible con Firestore';

  static const _usersKey = 'movea_users';
  static const _sessionKey = 'movea_session';
  static const _catalogKey = 'movea_catalog_v1';
  static const _seedKey = 'movea_demo_seeded_v1';
  static String _enrollKey(String uid) => 'movea_enrollments_$uid';
  static String _progressKey(String uid) => 'movea_progress_$uid';
  static String _purchasesKey(String uid) => 'movea_purchases_$uid';
  static String _subscriptionKey(String uid) => 'movea_subscription_$uid';
  static const _promoKey = 'movea_promo_settings';
  static const _productsKey = 'movea_products';

  static const _demoStudentId = 'demo-student';
  static const _demoBallet = '00000000-0000-0000-0000-000000000011';

  /// Cuentas de prueba (las mismas que rellena la pantalla de login).
  static const _demoUsers = {
    'alumno@movea.dance': {
      'id': _demoStudentId,
      'email': 'alumno@movea.dance',
      'password': 'alumno123',
      'display_name': 'Alumna Movea',
      'role': 'student',
    },
    'admin@movea.dance': {
      'id': 'demo-admin',
      'email': 'admin@movea.dance',
      'password': 'admin123',
      'display_name': 'Admin Movea',
      'role': 'admin',
    },
  };

  late SharedPreferences _prefs;
  final _authCtrl = StreamController<Profile?>.broadcast();
  final _random = Random();
  Profile? _current;
  Map<String, dynamic>? _catalog;

  @override
  Profile? get currentUser => _current;

  @override
  Stream<Profile?> get authChanges => _authCtrl.stream;

  @override
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    if (!enableDemoAuth) return;
    final users = _readUsers();
    var changed = false;
    _demoUsers.forEach((email, data) {
      if (!users.containsKey(email)) {
        users[email] = Map<String, dynamic>.from(data);
        changed = true;
      }
    });
    if (changed) await _writeUsers(users);
    await _seedDemoData();

    final uid = _prefs.getString(_sessionKey);
    if (uid != null) {
      final user = users.values.where((u) => u['id'] == uid).firstOrNull;
      _current = user == null ? null : _toProfile(user);
    }
  }

  /// La alumna demo arranca con "Ballet Inicial" comprado y algo de progreso,
  /// para poder probar Mis cursos, el progreso y "continuar" sin comprar.
  Future<void> _seedDemoData() async {
    if (_prefs.getBool(_seedKey) == true) return;
    final now = DateTime.now();
    await _prefs.setStringList(_enrollKey(_demoStudentId), [_demoBallet]);
    await _prefs.setString(
      _purchasesKey(_demoStudentId),
      jsonEncode([
        {
          'id': 'p-demo',
          'total_cents': 1900,
          'status': 'completed',
          'created_at': now.subtract(const Duration(days: 3)).toIso8601String(),
          'items': [
            {'item_type': 'course', 'course_id': _demoBallet, 'price_cents': 1900},
          ],
        },
      ]),
    );
    await _prefs.setString(
      _progressKey(_demoStudentId),
      jsonEncode({
        '00000000-0000-0000-0000-000000001101': {
          'completed': true,
          'position_seconds': 180,
          'updated_at': now.subtract(const Duration(days: 2)).toIso8601String(),
        },
        '00000000-0000-0000-0000-000000001102': {
          'completed': true,
          'position_seconds': 420,
          'updated_at': now.subtract(const Duration(days: 1)).toIso8601String(),
        },
        '00000000-0000-0000-0000-000000001103': {
          'completed': false,
          'position_seconds': 95,
          'updated_at': now.subtract(const Duration(hours: 5)).toIso8601String(),
        },
      }),
    );
    await _prefs.setBool(_seedKey, true);
  }

  String _newId(String prefix) => '$prefix-${DateTime.now().microsecondsSinceEpoch}-${_random.nextInt(1 << 30)}';

  // ------------------------------------------------------------------ Auth

  Map<String, dynamic> _readUsers() {
    final raw = _prefs.getString(_usersKey);
    if (raw == null) return {};
    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  Future<void> _writeUsers(Map<String, dynamic> users) => _prefs.setString(_usersKey, jsonEncode(users));

  Profile _toProfile(dynamic u) => Profile(
        id: u['id'] as String,
        email: u['email'] as String,
        displayName: u['display_name'] as String?,
        avatarUrl: u['avatar_url'] as String?,
        role: (u['role'] ?? 'student') as String,
      );

  Future<void> _setSession(Profile? p) async {
    _current = p;
    if (p == null) {
      await _prefs.remove(_sessionKey);
    } else {
      await _prefs.setString(_sessionKey, p.id);
    }
    _authCtrl.add(p);
  }

  @override
  Future<String?> signIn(String email, String password) async {
    final user = _readUsers()[email.trim().toLowerCase()];
    if (user == null || user['password'] != password) return 'Invalid login credentials';
    await _setSession(_toProfile(user));
    return null;
  }

  @override
  Future<String?> signUp(String email, String password, String displayName) async {
    final key = email.trim().toLowerCase();
    final users = _readUsers();
    if (users.containsKey(key)) return 'User already registered';
    if (password.length < 6) return 'Password should be at least 6 characters';
    final user = {
      'id': _newId('u'),
      'email': key,
      'password': password,
      'display_name': displayName,
      'role': 'student',
    };
    users[key] = user;
    await _writeUsers(users);
    await _setSession(_toProfile(user));
    return null;
  }

  @override
  Future<void> signOut() => _setSession(null);

  @override
  Future<String?> resetPassword(String email) async => null; // simulado: siempre "enviado"

  // ---------------------------------------------------------------- Perfil

  @override
  Future<String?> updateProfile({String? displayName, Uint8List? avatarBytes, bool removeAvatar = false}) async {
    final p = _current;
    if (p == null) return 'No hay sesión';
    final users = _readUsers();
    final user = users[p.email];
    if (user == null) return 'Usuario no encontrado';
    if (displayName != null) user['display_name'] = displayName;
    if (removeAvatar) user['avatar_url'] = null;
    if (avatarBytes != null) user['avatar_url'] = 'data:image/jpeg;base64,${base64Encode(avatarBytes)}';
    await _writeUsers(users);
    await _setSession(_toProfile(user));
    return null;
  }

  @override
  Future<String?> changeEmail(String newEmail, String currentPassword) async {
    final p = _current;
    if (p == null) return 'No hay sesión';
    final key = newEmail.trim().toLowerCase();
    if (!key.contains('@')) return 'Introduce un correo válido';
    final users = _readUsers();
    final user = users[p.email];
    if (user == null) return 'Usuario no encontrado';
    if (user['password'] != currentPassword) return 'La contraseña actual no es correcta';
    if (key == p.email) return null;
    if (users.containsKey(key)) return 'Ya existe una cuenta con este correo';
    users.remove(p.email);
    user['email'] = key;
    users[key] = user;
    await _writeUsers(users);
    await _setSession(_toProfile(user));
    return null;
  }

  @override
  Future<String?> changePassword(String currentPassword, String newPassword) async {
    final p = _current;
    if (p == null) return 'No hay sesión';
    if (newPassword.length < 6) return 'La nueva contraseña debe tener al menos 6 caracteres';
    final users = _readUsers();
    final user = users[p.email];
    if (user == null) return 'Usuario no encontrado';
    if (user['password'] != currentPassword) return 'La contraseña actual no es correcta';
    user['password'] = newPassword;
    await _writeUsers(users);
    return null;
  }

  // -------------------------------------------------------------- Catálogo

  Future<Map<String, dynamic>> _data() async {
    if (_catalog != null) return _catalog!;
    final stored = _prefs.getString(_catalogKey);
    final raw = stored ?? await rootBundle.loadString('assets/data/catalog.json');
    _catalog = jsonDecode(raw) as Map<String, dynamic>;
    if (stored == null) await _saveCatalog();
    return _catalog!;
  }

  Future<void> _saveCatalog() => _prefs.setString(_catalogKey, jsonEncode(_catalog));

  List<Map<String, dynamic>> _table(Map<String, dynamic> d, String name) {
    final list = (d[name] as List?) ?? [];
    final typed = list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    d[name] = typed; // normaliza para poder mutar en sitio
    return typed;
  }

  Course _courseWithInstructor(Map<String, dynamic> d, Map<String, dynamic> c) {
    final ins = _table(d, 'instructors').where((i) => i['id'] == c['instructor_id']).firstOrNull;
    return Course.fromJson({...c, 'instructors': ins});
  }

  Future<List<Course>> _allCourses() async {
    final d = await _data();
    return _table(d, 'courses').map((c) => _courseWithInstructor(d, c)).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }

  Future<ApiResult<T>> _guard<T>(Future<T> Function() fn, T fallback) async {
    try {
      return ApiResult(await fn());
    } catch (e) {
      return ApiResult(fallback, e.toString());
    }
  }

  @override
  Future<ApiResult<List<Course>>> fetchCourses() => _guard(_allCourses, const []);

  @override
  Future<ApiResult<List<Course>>> fetchFeaturedCourses() =>
      _guard(() async => (await _allCourses()).where((c) => c.isFeatured).toList(), const []);

  @override
  Future<ApiResult<(Course?, List<CourseModule>)>> fetchCourseDetail(String id) async {
    final res = await _guard<(Course?, List<CourseModule>)>(() async {
      final d = await _data();
      final c = _table(d, 'courses').where((c) => c['id'] == id).firstOrNull;
      if (c == null) return (null, <CourseModule>[]);
      final lessons = _table(d, 'lessons').map(Lesson.fromJson).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      final modules = _table(d, 'modules')
          .where((m) => m['course_id'] == id)
          .map((m) => CourseModule.fromJson(m, lessons.where((l) => l.moduleId == m['id']).toList()))
          .toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      return (_courseWithInstructor(d, c), modules);
    }, (null, const []));
    if (!res.hasError && res.data.$1 == null) return ApiResult(res.data, 'Curso no encontrado');
    return res;
  }

  @override
  Future<ApiResult<List<CoursePackage>>> fetchPackages() => _guard(() async {
        final d = await _data();
        final courses = {for (final c in await _allCourses()) c.id: c};
        final links = _table(d, 'package_courses');
        return _table(d, 'packages').map((p) {
          final pc = links
              .where((l) => l['package_id'] == p['id'])
              .map((l) => courses[l['course_id']])
              .whereType<Course>()
              .toList();
          return CoursePackage.fromJson(p, pc);
        }).toList();
      }, const []);

  @override
  Future<ApiResult<List<Instructor>>> fetchInstructors() => _guard(() async {
        final d = await _data();
        return _table(d, 'instructors').map(Instructor.fromJson).toList();
      }, const []);

  // --------------------------------------------------- Datos de la alumna

  String? get _uid => currentUser?.id;

  List<String> _readEnrollments(String uid) => _prefs.getStringList(_enrollKey(uid)) ?? [];

  @override
  Future<ApiResult<List<String>>> fetchEnrolledCourseIds() async {
    final uid = _uid;
    if (uid == null) return const ApiResult([]);
    return ApiResult(_readEnrollments(uid));
  }

  Map<String, dynamic> _readProgress(String uid) {
    final raw = _prefs.getString(_progressKey(uid));
    return raw == null ? {} : Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  @override
  Future<ApiResult<Map<String, LessonProgress>>> fetchLessonProgress() async {
    final uid = _uid;
    if (uid == null) return const ApiResult({});
    final raw = _readProgress(uid);
    return ApiResult({
      for (final e in raw.entries)
        e.key: LessonProgress(
          completed: e.value['completed'] == true,
          positionSeconds: (e.value['position_seconds'] as num?)?.toInt() ?? 0,
          updatedAt: DateTime.tryParse('${e.value['updated_at']}'),
        ),
    });
  }

  @override
  Future<String?> upsertProgress(String lessonId, bool completed, int positionSeconds) async {
    final uid = _uid;
    if (uid == null) return 'No hay sesión';
    final raw = _readProgress(uid);
    raw[lessonId] = {
      'completed': completed,
      'position_seconds': positionSeconds,
      'updated_at': DateTime.now().toIso8601String(),
    };
    await _prefs.setString(_progressKey(uid), jsonEncode(raw));
    return null;
  }

  /// Misma lógica que tenía la función SQL `checkout()`: salta cursos ya
  /// comprados y paquetes cuyos cursos ya tiene todos (evita duplicados).
  @override
  Future<ApiResult<CheckoutResult>> checkout(List<CartItem> items, {ShippingInfo? shipping}) async {
    final uid = _uid;
    if (uid == null) return const ApiResult(CheckoutResult(), 'Not authenticated');
    final d = await _data();
    final owned = _readEnrollments(uid).toSet();
    final firstFree = !_hasCoursePurchase(uid) && _readPromo().firstFreeEnabled;
    final links = _table(d, 'package_courses');
    final newCourseIds = <String>[];
    final purchaseItems = <Map<String, dynamic>>[];
    final products = _readProducts();
    final stockCuts = <(String, String, int)>[]; // producto, talla, unidades
    var total = 0;

    for (final item in items) {
      if (item.itemType == 'product') {
        final p = products.where((p) => p.id == item.itemId && p.isPublished).firstOrNull;
        if (p == null) return const ApiResult(CheckoutResult(), 'Uno de los productos ya no está disponible.');
        final variant = item.variant ?? Product.singleSize;
        if (!p.variants.contains(variant)) return ApiResult(const CheckoutResult(), 'La talla $variant de "${p.name}" ya no existe.');
        if (item.quantity < 1 || item.quantity > 10) return const ApiResult(CheckoutResult(), 'Cantidad no válida.');
        final have = p.stockOf(variant);
        if (have < item.quantity) {
          return ApiResult(const CheckoutResult(), 'Sin stock suficiente de "${p.name}" talla $variant (quedan $have).');
        }
        final line = p.priceCents * item.quantity;
        total += line;
        stockCuts.add((p.id, variant, item.quantity));
        purchaseItems.add({
          'item_type': 'product',
          'product_id': p.id,
          'name': p.name,
          'variant': variant,
          'quantity': item.quantity,
          'price_cents': line,
        });
        continue;
      }
      if (item.itemType == 'course') {
        final c = _table(d, 'courses').where((c) => c['id'] == item.itemId).firstOrNull;
        if (c == null || owned.contains(item.itemId) || newCourseIds.contains(item.itemId)) continue;
        final price = (c['price_cents'] as num).toInt();
        total += price;
        newCourseIds.add(item.itemId);
        purchaseItems.add({'item_type': 'course', 'course_id': item.itemId, 'price_cents': price});
      } else if (item.itemType == 'package') {
        final p = _table(d, 'packages').where((p) => p['id'] == item.itemId).firstOrNull;
        if (p == null) continue;
        final pkgCourses = links.where((l) => l['package_id'] == item.itemId).map((l) => l['course_id'] as String);
        final missing = pkgCourses.where((id) => !owned.contains(id) && !newCourseIds.contains(id)).toList();
        if (missing.isEmpty) continue;
        final price = (p['price_cents'] as num).toInt();
        total += price;
        newCourseIds.addAll(missing);
        purchaseItems.add({'item_type': 'package', 'package_id': item.itemId, 'price_cents': price});
      }
    }

    if (purchaseItems.isEmpty) {
      return const ApiResult(CheckoutResult(message: 'Ya tienes todos los cursos seleccionados'));
    }

    if (stockCuts.isNotEmpty) {
      final invalid = shipping?.validate() ?? (shipping == null ? 'Completa los datos de envío.' : null);
      if (invalid != null) return ApiResult(const CheckoutResult(), invalid);
    }

    // Promoción "Primera clase gratis": primer curso de la primera compra.
    if (firstFree) {
      final free = purchaseItems.where((i) => i['item_type'] == 'course').firstOrNull;
      if (free != null) {
        total -= (free['price_cents'] as num).toInt();
        free['price_cents'] = 0;
        free['promo'] = 'first_free';
      }
    }

    final purchaseId = _newId('p');
    if (stockCuts.isNotEmpty) {
      final updated = [
        for (final p in products)
          stockCuts.any((c) => c.$1 == p.id)
              ? p.copyWith(stock: {
                  ...p.stock,
                  for (final c in stockCuts.where((c) => c.$1 == p.id)) c.$2: p.stockOf(c.$2) - c.$3,
                })
              : p,
      ];
      await _writeProducts(updated);
    }
    await _prefs.setStringList(_enrollKey(uid), [...owned, ...newCourseIds]);
    final purchases = _readPurchases(uid)
      ..insert(0, {
        'id': purchaseId,
        'total_cents': total,
        'status': 'completed',
        'created_at': DateTime.now().toIso8601String(),
        'items': purchaseItems,
        if (stockCuts.isNotEmpty) 'shipping': shipping!.toJson(),
      });
    await _prefs.setString(_purchasesKey(uid), jsonEncode(purchases));

    return ApiResult(CheckoutResult(purchaseId: purchaseId, totalCents: total, enrolledCourseIds: newCourseIds));
  }

  List<Map<String, dynamic>> _readPurchases(String uid) {
    final raw = _prefs.getString(_purchasesKey(uid));
    return raw == null ? [] : (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<ApiResult<List<Purchase>>> fetchPurchases() async {
    final uid = _uid;
    if (uid == null) return const ApiResult([]);
    return ApiResult(_readPurchases(uid)
        .map((p) => Purchase(
              id: p['id'] as String,
              totalCents: (p['total_cents'] as num).toInt(),
              status: p['status'] as String,
              createdAt: DateTime.tryParse(p['created_at'] as String) ?? DateTime.now(),
              items: (p['items'] as List).cast<Map<String, dynamic>>().map(PurchaseItem.fromJson).toList(),
              shipping: ShippingInfo.fromJson(p['shipping']),
            ))
        .toList());
  }

  // ----------------------------------------------------------- Tienda

  List<Product> _readProducts() {
    final raw = _prefs.getString(_productsKey);
    if (raw == null) return [];
    try {
      return [for (final j in (jsonDecode(raw) as List)) Product.fromJson(Map<String, dynamic>.from(j as Map))];
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeProducts(List<Product> products) => _prefs.setString(
        _productsKey,
        jsonEncode([for (final p in products) {'id': p.id, ...p.toJson(), 'stock': p.stock}]),
      );

  @override
  Future<ApiResult<List<Product>>> fetchProducts() async {
    final admin = currentUser?.isAdmin ?? false;
    final list = _readProducts().where((p) => admin || p.isPublished).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return ApiResult(list);
  }

  @override
  Future<ApiResult<Product?>> fetchProduct(String id) async =>
      ApiResult((await fetchProducts()).data.where((p) => p.id == id).firstOrNull);

  @override
  Future<ApiResult<String>> saveProduct(Product product) async {
    final err = _adminError() ?? product.validate();
    if (err != null) return ApiResult('', err);
    final all = _readProducts();
    final id = product.id.isEmpty ? _newId('prod') : product.id;
    final i = all.indexWhere((p) => p.id == id);
    final next = product.copyWith(
      id: id,
      stock: {for (final v in product.variants) v: product.stock[v] ?? 0},
      sortOrder: i >= 0 ? all[i].sortOrder : _nextSort([for (final p in all) {'sort_order': p.sortOrder}]),
    );
    if (i >= 0) {
      all[i] = next;
    } else {
      all.add(next);
    }
    await _writeProducts(all);
    return ApiResult(id);
  }

  @override
  Future<String?> deleteProduct(String id) async {
    final err = _adminError();
    if (err != null) return err;
    await _writeProducts(_readProducts().where((p) => p.id != id).toList());
    return null;
  }

  // ------------------------------------------------------- Promociones

  /// Ya compró algún curso o paquete. Las compras solo de tienda no gastan la promoción.
  bool _hasCoursePurchase(String uid) =>
      _readPurchases(uid).any((p) => (p['items'] as List).any((i) => (i as Map)['item_type'] != 'product'));

  PromoSettings _readPromo() {
    final raw = _prefs.getString(_promoKey);
    if (raw == null) return PromoSettings.defaults;
    try {
      return PromoSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return PromoSettings.defaults;
    }
  }

  @override
  Future<ApiResult<PromoSettings>> fetchPromoSettings() async => ApiResult(_readPromo());

  @override
  Future<String?> savePromoSettings(PromoSettings settings) async {
    final err = _adminError() ?? settings.validate();
    if (err != null) return err;
    await _prefs.setString(_promoKey, jsonEncode(settings.toJson()));
    return null;
  }

  @override
  Future<ApiResult<bool>> isFirstPurchaseEligible() async {
    final uid = _uid;
    if (uid == null) return const ApiResult(false);
    return ApiResult(!_hasCoursePurchase(uid) && _readPromo().firstFreeEnabled);
  }

  Subscription? _readSubscription(String uid) {
    final raw = _prefs.getString(_subscriptionKey(uid));
    if (raw == null) return null;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return Subscription(
      status: j['status'] as String,
      currentPeriodEnd: DateTime.parse(j['current_period_end'] as String),
      paidCents: (j['paid_cents'] as num).toInt(),
      firstMonthDiscount: j['first_month_discount'] == true,
      plan: SubscriptionPlan.all.contains(j['plan']) ? j['plan'] as String : SubscriptionPlan.monthly,
    );
  }

  @override
  Future<ApiResult<Subscription?>> fetchSubscription() async {
    final uid = _uid;
    return ApiResult(uid == null ? null : _readSubscription(uid));
  }

  @override
  Future<String?> subscribe({String plan = SubscriptionPlan.monthly}) async {
    final uid = _uid;
    if (uid == null) return 'No hay sesión';
    if (!SubscriptionPlan.all.contains(plan)) return 'Plan no válido.';
    final current = _readSubscription(uid);
    if (current != null && current.isActive && !current.canceled) return 'Ya tienes un plan activo.';
    final promo = _readPromo();
    final plus = plan == SubscriptionPlan.plus;
    // El descuento del primer mes es del plan mensual y solo si nunca se había suscrito.
    final first = current == null && !plus;
    await _prefs.setString(
      _subscriptionKey(uid),
      jsonEncode({
        'status': 'active',
        'plan': plan,
        'current_period_end': DateTime.now().add(const Duration(days: Promotions.periodDays)).toIso8601String(),
        'paid_cents': plus ? promo.plusPriceCents : (first ? promo.firstMonthCents : promo.monthlyPriceCents),
        'first_month_discount': first,
      }),
    );
    return null;
  }

  @override
  Future<String?> cancelSubscription() async {
    final uid = _uid;
    final current = uid == null ? null : _readSubscription(uid);
    if (uid == null || current == null) return 'No tienes una suscripción.';
    await _prefs.setString(
      _subscriptionKey(uid),
      jsonEncode({
        'status': 'canceled',
        'plan': current.plan,
        'current_period_end': current.currentPeriodEnd.toIso8601String(),
        'paid_cents': current.paidCents,
        'first_month_discount': current.firstMonthDiscount,
      }),
    );
    return null;
  }

  // -------------------------------------------------------- Administración

  String? _adminError() => (currentUser?.isAdmin ?? false) ? null : 'No autorizado: se requiere una cuenta de administración';

  Future<void> dispose() => _authCtrl.close();

  /// Inserta o reemplaza una fila por `id`. Devuelve el id final.
  Future<ApiResult<String>> _upsertRow(String table, Map<String, dynamic> row, String prefix) async {
    final err = _adminError();
    if (err != null) return ApiResult('', err);
    final d = await _data();
    final rows = _table(d, table);
    final id = (row['id'] as String?)?.isNotEmpty == true ? row['id'] as String : _newId(prefix);
    row['id'] = id;
    final idx = rows.indexWhere((r) => r['id'] == id);
    if (idx >= 0) {
      rows[idx] = {...rows[idx], ...row};
    } else {
      rows.add(row);
    }
    await _saveCatalog();
    return ApiResult(id);
  }

  int _nextSort(List<Map<String, dynamic>> rows) =>
      rows.fold<int>(0, (m, r) => max(m, (r['sort_order'] as num?)?.toInt() ?? 0)) + 1;

  @override
  Future<ApiResult<String>> saveInstructor(Instructor instructor) =>
      _upsertRow('instructors', instructor.toJson(), 'ins');

  @override
  Future<String?> deleteInstructor(String id) async {
    final err = _adminError();
    if (err != null) return err;
    final d = await _data();
    _table(d, 'instructors').removeWhere((i) => i['id'] == id);
    for (final c in _table(d, 'courses')) {
      if (c['instructor_id'] == id) c['instructor_id'] = null;
    }
    await _saveCatalog();
    return null;
  }

  @override
  Future<ApiResult<String>> saveCourse(Course course) async {
    final row = course.toJson();
    if (course.id.isEmpty) row['sort_order'] = _nextSort(_table(await _data(), 'courses'));
    return _upsertRow('courses', row, 'course');
  }

  @override
  Future<String?> deleteCourse(String id) async {
    final err = _adminError();
    if (err != null) return err;
    final d = await _data();
    final moduleIds = _table(d, 'modules').where((m) => m['course_id'] == id).map((m) => m['id']).toSet();
    _table(d, 'lessons').removeWhere((l) => moduleIds.contains(l['module_id']));
    _table(d, 'modules').removeWhere((m) => m['course_id'] == id);
    _table(d, 'package_courses').removeWhere((l) => l['course_id'] == id);
    _table(d, 'courses').removeWhere((c) => c['id'] == id);
    await _saveCatalog();
    return null;
  }

  @override
  Future<ApiResult<String>> saveModule(CourseModule module) async {
    final row = module.toJson();
    if (module.id.isEmpty) {
      row['sort_order'] =
          _nextSort(_table(await _data(), 'modules').where((m) => m['course_id'] == module.courseId).toList());
    }
    return _upsertRow('modules', row, 'mod');
  }

  @override
  Future<String?> deleteModule(String id) async {
    final err = _adminError();
    if (err != null) return err;
    final d = await _data();
    _table(d, 'lessons').removeWhere((l) => l['module_id'] == id);
    _table(d, 'modules').removeWhere((m) => m['id'] == id);
    await _saveCatalog();
    return null;
  }

  @override
  Future<ApiResult<String>> saveLesson(Lesson lesson) async {
    final row = lesson.toJson();
    if (lesson.id.isEmpty) {
      row['sort_order'] =
          _nextSort(_table(await _data(), 'lessons').where((l) => l['module_id'] == lesson.moduleId).toList());
    }
    return _upsertRow('lessons', row, 'les');
  }

  @override
  Future<String?> deleteLesson(String id) async {
    final err = _adminError();
    if (err != null) return err;
    final d = await _data();
    _table(d, 'lessons').removeWhere((l) => l['id'] == id);
    await _saveCatalog();
    return null;
  }

  @override
  Future<ApiResult<String>> savePackage(CoursePackage package, List<String> courseIds) async {
    final res = await _upsertRow('packages', package.toJson(), 'pkg');
    if (res.hasError) return res;
    final d = await _data();
    final links = _table(d, 'package_courses')..removeWhere((l) => l['package_id'] == res.data);
    links.addAll(courseIds.map((c) => {'package_id': res.data, 'course_id': c}));
    await _saveCatalog();
    return res;
  }

  @override
  Future<String?> deletePackage(String id) async {
    final err = _adminError();
    if (err != null) return err;
    final d = await _data();
    _table(d, 'package_courses').removeWhere((l) => l['package_id'] == id);
    _table(d, 'packages').removeWhere((p) => p['id'] == id);
    await _saveCatalog();
    return null;
  }
}
