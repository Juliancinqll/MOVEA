import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../models/models.dart';
import '../models/promotions.dart';
import 'backend.dart';
import 'firebase_auth_backend.dart';

/// Authentication is reused; every catalog, access and progress operation is
/// implemented here. Local demo purchases never grant access to Firestore data.
class FirebaseBackend extends FirebaseAuthBackend {
  FirebaseBackend({
    super.auth,
    FirebaseFirestore? firestore,
  }) : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;
  final _events = StreamController<Profile?>.broadcast();
  StreamSubscription<Profile?>? _authSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      _profileSubscription;
  String? _profileUid;
  String _role = 'student';
  Future<void>? _profileLoad;
  String? _profileError;
  int _generation = 0;

  @override
  bool get manualEnrollment => true;

  @override
  bool get instantCheckout => true;

  @override
  Profile? get currentUser {
    final user = super.currentUser;
    if (user == null) return null;
    return Profile(
        id: user.id,
        email: user.email,
        displayName: user.displayName,
        avatarUrl: user.avatarUrl,
        role: user.id == _profileUid ? _role : 'student');
  }

  @override
  Stream<Profile?> get authChanges => _events.stream;

  @override
  Future<void> init() async {
    await super.init();
    await _syncProfile();
    _authSubscription = super.authChanges.listen((_) {
      unawaited(_syncProfile());
    });
  }

  Future<void> _syncProfile() async {
    final user = super.currentUser;
    if (_profileUid == user?.id && _profileError == null) {
      await _profileLoad;
      _emit();
      return;
    }
    final generation = ++_generation;
    _profileUid = user?.id;
    _role = 'student';
    _profileError = null;
    final task = _switchProfile(user, generation);
    _profileLoad = task;
    await task;
  }

  void _emit() {
    if (!_events.isClosed) _events.add(currentUser);
  }

  Future<void> _switchProfile(Profile? user, int generation) async {
    await _profileSubscription?.cancel();
    if (generation != _generation) return;
    _profileSubscription = null;
    if (user == null) {
      _emit();
      return;
    }
    await _loadProfile(user, generation);
  }

  Future<void> _loadProfile(Profile user, int generation) async {
    try {
      final ref = _db.collection('users').doc(user.id);
      await _db.runTransaction((tx) async {
        final snapshot = await tx.get(ref);
        if (!snapshot.exists) {
          tx.set(ref, {
            'email': user.email,
            'display_name': user.displayName ?? '',
            'role': 'student',
            'created_at': FieldValue.serverTimestamp()
          });
        } else {
          tx.update(ref,
              {'email': user.email, 'display_name': user.displayName ?? ''});
        }
      });
      final snapshot = await ref.get();
      if (generation != _generation) return;
      _role = snapshot.data()?['role'] == 'admin' ? 'admin' : 'student';
      _profileSubscription = ref.snapshots().listen((snapshot) {
        if (generation != _generation) return;
        _role = snapshot.data()?['role'] == 'admin' ? 'admin' : 'student';
        _emit();
      }, onError: (Object error) {
        if (generation != _generation) return;
        _role = 'student';
        _profileError = _error(error);
        _emit();
      });
    } catch (error) {
      if (generation != _generation) return;
      _profileError = _error(error);
    }
    if (generation == _generation) _emit();
  }

  @override
  Future<String?> signIn(String email, String password) async {
    final error = await super.signIn(email, password);
    if (error != null) return error;
    await _syncProfile();
    return _profileError;
  }

  @override
  Future<String?> signInWithGoogle() async {
    final error = await super.signInWithGoogle();
    if (error != null) return error;
    // Crea (o actualiza) users/{uid} igual que con correo y contraseña.
    await _syncProfile();
    return _profileError;
  }

  @override
  Future<String?> signUp(
      String email, String password, String displayName) async {
    final error = await super.signUp(email, password, displayName);
    if (error != null) return error;
    await _syncProfile();
    if (_profileError == null) {
      return _write(() => _db
          .collection('users')
          .doc(currentUser!.id)
          .update({'display_name': displayName.trim()}));
    }
    return 'La cuenta fue creada, pero no pudimos guardar tu perfil. Inicia sesión para reintentarlo.';
  }

  @override
  Future<void> signOut() async {
    await super.signOut();
    await _syncProfile();
  }

  @override
  Future<String?> updateProfile(
      {String? displayName,
      Uint8List? avatarBytes,
      bool removeAvatar = false}) async {
    final error = await super.updateProfile(
        displayName: displayName,
        avatarBytes: avatarBytes,
        removeAvatar: removeAvatar);
    if (error != null) return error;
    if (displayName != null) {
      return _write(() => _db
          .collection('users')
          .doc(_uid)
          .update({'display_name': displayName.trim()}));
    }
    return null;
  }

  String get _uid =>
      currentUser?.id ?? (throw StateError('Inicia sesión para continuar.'));
  bool get _admin => currentUser?.isAdmin ?? false;
  void _requireAdmin() {
    if (!_admin) {
      throw StateError('Solo administración puede realizar esta acción.');
    }
  }

  String _error(Object error) {
    if (error is StateError) return error.message.toString();
    if (error is FirebaseException) {
      return switch (error.code) {
        'permission-denied' =>
          'No tienes permiso para esta operación. Verifica tu sesión y los permisos del proyecto.',
        'unavailable' ||
        'deadline-exceeded' =>
          'No se pudo conectar. Revisa tu conexión e inténtalo de nuevo.',
        _ => 'No se pudo guardar o cargar la información. Inténtalo de nuevo.',
      };
    }
    return 'No se pudo completar la operación. Inténtalo de nuevo.';
  }

  Future<ApiResult<T>> _read<T>(Future<T> Function() action, T fallback) async {
    try {
      return ApiResult(await action());
    } catch (error) {
      return ApiResult(fallback, _error(error));
    }
  }

  Future<String?> _write(Future<void> Function() action) async {
    try {
      await action();
      return null;
    } catch (error) {
      return _error(error);
    }
  }

  Map<String, dynamic> _json(DocumentSnapshot<Map<String, dynamic>> doc) =>
      {...?doc.data(), 'id': doc.id};

  Future<List<Course>> _courses() async {
    Query<Map<String, dynamic>> query = _db.collection('courses');
    if (!_admin) query = query.where('is_published', isEqualTo: true);
    final docs = await query.get();
    final instructors = await _db.collection('instructors').get();
    final byId = {for (final doc in instructors.docs) doc.id: _json(doc)};
    return docs.docs
        .map((doc) => Course.fromJson(
            {..._json(doc), 'instructors': byId[doc.data()['instructor_id']]}))
        .toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }

  @override
  Future<ApiResult<List<Course>>> fetchCourses() => _read(_courses, []);
  @override
  Future<ApiResult<List<Course>>> fetchFeaturedCourses() => _read(
      () async => (await _courses()).where((c) => c.isFeatured).toList(), []);
  @override
  Future<ApiResult<List<Instructor>>> fetchInstructors() => _read(
      () async => (await _db.collection('instructors').get())
          .docs
          .map((d) => Instructor.fromJson(_json(d)))
          .toList(),
      []);

  Future<bool> _hasAccess(String courseId) async {
    if (_admin) return true;
    if (currentUser == null) return false;
    if (await _subscriptionActive()) return true;
    return (await _db
                .collection('users')
                .doc(_uid)
                .collection('enrollments')
                .doc(courseId)
                .get())
            .data()?['active'] ==
        true;
  }

  @override
  Future<ApiResult<(Course?, List<CourseModule>)>> fetchCourseDetail(
          String id) =>
      _read(() async {
        final doc = await _db.collection('courses').doc(id).get();
        if (!doc.exists) throw StateError('Curso no encontrado.');
        final data = _json(doc);
        final instructorId = data['instructor_id'] as String?;
        if (instructorId != null) {
          data['instructors'] = _json(
              await _db.collection('instructors').doc(instructorId).get());
        }
        final modules = await _db
            .collection('modules')
            .where('course_id', isEqualTo: id)
            .get();
        final lessons = await _db
            .collection('lessons')
            .where('course_id', isEqualTo: id)
            .get();
        final canWatch = await _hasAccess(id);
        final loadedLessons =
            await Future.wait(lessons.docs.map((lesson) async {
          final data = _json(lesson);
          // Public metadata never contains a paid video's URL.
          if (canWatch || data['is_free_sample'] == true) {
            data['video_url'] =
                (await _db.collection('lesson_videos').doc(lesson.id).get())
                    .data()?['video_url'];
          }
          return Lesson.fromJson(data);
        }));
        loadedLessons.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        final result = modules.docs
            .map((m) => CourseModule.fromJson(_json(m),
                loadedLessons.where((l) => l.moduleId == m.id).toList()))
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        return (Course.fromJson(data), result);
      }, (null, <CourseModule>[]));

  @override
  Future<ApiResult<List<CoursePackage>>> fetchPackages() => _read(() async {
        final courses = {for (final c in await _courses()) c.id: c};
        final docs = await _db.collection('packages').get();
        return docs.docs
            .map((p) => CoursePackage.fromJson(
                _json(p),
                (p.data()['course_ids'] as List? ?? [])
                    .map((id) => courses[id])
                    .whereType<Course>()
                    .toList()))
            .toList();
      }, []);

  @override
  Future<ApiResult<List<String>>> fetchEnrolledCourseIds() async {
    if (currentUser == null) return const ApiResult([]);
    return _enrollments(_uid);
  }

  Future<ApiResult<List<String>>> _enrollments(String uid) => _read(
      () async => (await _db
              .collection('users')
              .doc(uid)
              .collection('enrollments')
              .where('active', isEqualTo: true)
              .get())
          .docs
          .map((d) => d.id)
          .toList(),
      []);

  @override
  Future<ApiResult<Map<String, LessonProgress>>> fetchLessonProgress() async {
    if (currentUser == null) return const ApiResult({});
    return _read(() async {
      final docs =
          await _db.collection('users').doc(_uid).collection('progress').get();
      return {
        for (final doc in docs.docs)
          doc.id: LessonProgress(
              completed: doc.data()['completed'] == true,
              positionSeconds:
                  (doc.data()['position_seconds'] as num?)?.toInt() ?? 0,
              updatedAt: (doc.data()['updated_at'] as Timestamp?)?.toDate())
      };
    }, {});
  }

  @override
  Future<String?> upsertProgress(
          String lessonId, bool completed, int positionSeconds) =>
      _write(() async {
        final uid = _uid;
        final lesson = await _db.collection('lessons').doc(lessonId).get();
        if (!lesson.exists) throw StateError('Clase no encontrada.');
        await _db
            .collection('users')
            .doc(uid)
            .collection('progress')
            .doc(lessonId)
            .set({
          'course_id': lesson.data()!['course_id'],
          'completed': completed,
          'position_seconds': positionSeconds < 0 ? 0 : positionSeconds,
          'updated_at': FieldValue.serverTimestamp(),
        });
      });

  /// Compra simulada (no hay cobro real): habilita los cursos al instante y registra la
  /// compra. Los precios se leen del catálogo, nunca del carrito.
  @override
  Future<ApiResult<CheckoutResult>> checkout(List<CartItem> items, {ShippingInfo? shipping}) =>
      _read(() async {
        final uid = _uid;
        if (items.isEmpty) throw StateError('Selecciona al menos un curso.');
        final newIds = <String>{};
        final purchaseItems = <Map<String, dynamic>>[];
        final stockCuts = <(DocumentReference<Map<String, dynamic>>, int)>[];
        var total = 0;

        Future<int> publishedPrice(String id) async {
          final course = await _db.collection('courses').doc(id).get();
          if (!course.exists || course.data()?['is_published'] != true) {
            throw StateError('Uno de los cursos ya no está disponible.');
          }
          return (course.data()?['price_cents'] as num?)?.toInt() ?? 0;
        }

        for (final item in items) {
          if (item.itemType == 'product') {
            final product = await _db.collection('products').doc(item.itemId).get();
            final data = product.data();
            if (!product.exists || data?['is_published'] != true) {
              throw StateError('Uno de los productos ya no está disponible.');
            }
            final name = (data?['name'] as String?) ?? 'Producto';
            final variant = item.variant ?? Product.singleSize;
            if (item.quantity < 1 || item.quantity > 10) throw StateError('Cantidad no válida.');
            final stock = await product.reference.collection('stock').doc(variant).get();
            if (!stock.exists) throw StateError('La talla $variant de "$name" ya no existe.');
            final have = (stock.data()?['qty'] as num?)?.toInt() ?? 0;
            if (have < item.quantity) {
              throw StateError('Sin stock suficiente de "$name" talla $variant (quedan $have).');
            }
            final line = ((data?['price_cents'] as num?)?.toInt() ?? 0) * item.quantity;
            total += line;
            stockCuts.add((stock.reference, item.quantity));
            purchaseItems.add({
              'item_type': 'product',
              'product_id': item.itemId,
              'name': name,
              'variant': variant,
              'quantity': item.quantity,
              'price_cents': line,
            });
            continue;
          }
          if (item.itemType == 'course') {
            if (newIds.contains(item.itemId) || await _hasAccess(item.itemId)) continue;
            final price = await publishedPrice(item.itemId);
            newIds.add(item.itemId);
            total += price;
            purchaseItems.add({'item_type': 'course', 'course_id': item.itemId, 'price_cents': price});
          } else if (item.itemType == 'package') {
            final package = await _db.collection('packages').doc(item.itemId).get();
            if (!package.exists) throw StateError('Uno de los paquetes ya no está disponible.');
            final courseIds = List<String>.from(package.data()?['course_ids'] ?? []);
            final missing = <String>[];
            for (final id in courseIds) {
              if (newIds.contains(id) || await _hasAccess(id)) continue;
              await publishedPrice(id);
              missing.add(id);
            }
            if (missing.isEmpty) continue;
            final price = (package.data()?['price_cents'] as num?)?.toInt() ?? 0;
            newIds.addAll(missing);
            total += price;
            purchaseItems.add({'item_type': 'package', 'package_id': item.itemId, 'price_cents': price});
          }
        }
        if (newIds.isEmpty && stockCuts.isEmpty) {
          throw StateError('Ya tienes acceso a los cursos seleccionados.');
        }
        if (stockCuts.isNotEmpty) {
          final invalid = shipping?.validate() ?? (shipping == null ? 'Completa los datos de envío.' : null);
          if (invalid != null) throw StateError(invalid);
        }
        if (newIds.length > 10 || purchaseItems.length > 10) {
          throw StateError('Compra hasta 10 artículos a la vez.');
        }

        final userRef = _db.collection('users').doc(uid);

        // Promoción "Primera clase gratis": primer curso de la primera compra.
        if (!(await _hasCoursePurchase(userRef)) && (await _promoSettings()).firstFreeEnabled) {
          final free = purchaseItems.where((i) => i['item_type'] == 'course').firstOrNull;
          if (free != null) {
            total -= (free['price_cents'] as int);
            free['price_cents'] = 0;
            free['promo'] = 'first_free';
          }
        }

        final batch = _db.batch();
        for (final id in newIds) {
          // Un acceso desactivado por administración no se reactiva comprando.
          if ((await userRef.collection('enrollments').doc(id).get()).exists) {
            throw StateError('El acceso a uno de los cursos fue desactivado por administración.');
          }
          batch.set(userRef.collection('enrollments').doc(id), {
            'active': true,
            'updated_at': FieldValue.serverTimestamp(),
            'updated_by': uid,
          });
          batch.delete(userRef.collection('requests').doc(id));
        }
        // El stock baja en el mismo lote que la compra: si alguien se llevó la última unidad
        // un instante antes, las reglas rechazan el lote entero (el stock nunca queda negativo).
        for (final (ref, qty) in stockCuts) {
          batch.update(ref, {'qty': FieldValue.increment(-qty)});
        }
        final purchaseRef = userRef.collection('purchases').doc();
        batch.set(purchaseRef, {
          'total_cents': total,
          'status': 'completed',
          'created_at': FieldValue.serverTimestamp(),
          'items': purchaseItems,
          if (stockCuts.isNotEmpty) 'shipping': shipping!.toJson(),
        });
        await batch.commit();
        return CheckoutResult(
            purchaseId: purchaseRef.id, totalCents: total, enrolledCourseIds: newIds.toList());
      }, const CheckoutResult());

  // ----------------------------------------------------------- Tienda

  Future<Product> _toProduct(DocumentSnapshot<Map<String, dynamic>> doc) async {
    final stock = await doc.reference.collection('stock').get();
    return Product.fromJson(_json(doc), stock: {
      for (final s in stock.docs) s.id: (s.data()['qty'] as num?)?.toInt() ?? 0,
    });
  }

  @override
  Future<ApiResult<List<Product>>> fetchProducts() => _read(() async {
        Query<Map<String, dynamic>> query = _db.collection('products');
        if (!_admin) query = query.where('is_published', isEqualTo: true);
        final docs = (await query.get()).docs;
        final list = await Future.wait(docs.map(_toProduct));
        return list..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      }, []);

  @override
  Future<ApiResult<Product?>> fetchProduct(String id) => _read<Product?>(() async {
        final doc = await _db.collection('products').doc(id).get();
        if (!doc.exists || (!_admin && doc.data()?['is_published'] != true)) return null;
        return _toProduct(doc);
      }, null);

  @override
  Future<ApiResult<String>> saveProduct(Product product) async {
    try {
      _requireAdmin();
      final invalid = product.validate();
      if (invalid != null) return ApiResult('', invalid);
      final ref = product.id.isEmpty ? _db.collection('products').doc() : _db.collection('products').doc(product.id);
      final existing = await ref.get();
      final data = product.toJson();
      data['sort_order'] = existing.exists
          ? (existing.data()?['sort_order'] as num?)?.toInt() ?? 0
          : DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final oldStock = await ref.collection('stock').get();
      final batch = _db.batch();
      batch.set(ref, data);
      for (final v in product.variants) {
        batch.set(ref.collection('stock').doc(v), {'qty': product.stock[v] ?? 0});
      }
      for (final old in oldStock.docs) {
        if (!product.variants.contains(old.id)) batch.delete(old.reference);
      }
      await batch.commit();
      return ApiResult(ref.id);
    } catch (error) {
      return ApiResult('', _error(error));
    }
  }

  @override
  Future<String?> deleteProduct(String id) => _write(() async {
        _requireAdmin();
        final ref = _db.collection('products').doc(id);
        final batch = _db.batch();
        for (final s in (await ref.collection('stock').get()).docs) {
          batch.delete(s.reference);
        }
        batch.delete(ref);
        await batch.commit();
      });

  // ------------------------------------------------------ Promociones

  DocumentReference<Map<String, dynamic>> get _subscriptionRef =>
      _db.collection('users').doc(_uid).collection('subscription').doc('current');

  Subscription? _toSubscription(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final end = data?['current_period_end'];
    if (data == null || end is! Timestamp) return null;
    return Subscription(
      status: (data['status'] as String?) ?? 'active',
      currentPeriodEnd: end.toDate(),
      paidCents: (data['paid_cents'] as num?)?.toInt() ?? 0,
      firstMonthDiscount: data['first_month_discount'] == true,
      plan: SubscriptionPlan.all.contains(data['plan']) ? data['plan'] as String : SubscriptionPlan.monthly,
    );
  }

  Future<bool> _subscriptionActive() async {
    try {
      return _toSubscription(await _subscriptionRef.get())?.isActive ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Ya compró algún curso o paquete. Las compras solo de tienda no gastan la promoción.
  Future<bool> _hasCoursePurchase(DocumentReference<Map<String, dynamic>> userRef) async {
    final docs = (await userRef.collection('purchases').get()).docs;
    return docs.any((d) => (d.data()['items'] as List? ?? []).any((i) => (i as Map)['item_type'] != 'product'));
  }

  DocumentReference<Map<String, dynamic>> get _promoRef => _db.collection('settings').doc('promotions');

  Future<PromoSettings> _promoSettings() async {
    try {
      return PromoSettings.fromJson((await _promoRef.get()).data());
    } catch (_) {
      return PromoSettings.defaults;
    }
  }

  @override
  Future<ApiResult<PromoSettings>> fetchPromoSettings() async => _read(() async {
        final doc = await _promoRef.get();
        return PromoSettings.fromJson(doc.data());
      }, PromoSettings.defaults);

  @override
  Future<String?> savePromoSettings(PromoSettings settings) => _write(() async {
        _requireAdmin();
        final invalid = settings.validate();
        if (invalid != null) throw StateError(invalid);
        await _promoRef.set({
          ...settings.toJson(),
          'updated_at': FieldValue.serverTimestamp(),
          'updated_by': _uid,
        });
      });

  @override
  Future<ApiResult<bool>> isFirstPurchaseEligible() async {
    if (currentUser == null) return const ApiResult(false);
    return _read(() async {
      if (!(await _promoSettings()).firstFreeEnabled) return false;
      return !(await _hasCoursePurchase(_db.collection('users').doc(_uid)));
    }, false);
  }

  @override
  Future<ApiResult<Subscription?>> fetchSubscription() async {
    if (currentUser == null) return const ApiResult(null);
    return _read<Subscription?>(() async => _toSubscription(await _subscriptionRef.get()), null);
  }

  @override
  Future<String?> subscribe({String plan = SubscriptionPlan.monthly}) => _write(() async {
        if (!SubscriptionPlan.all.contains(plan)) throw StateError('Plan no válido.');
        final current = _toSubscription(await _subscriptionRef.get());
        if (current != null && current.isActive && !current.canceled) {
          throw StateError('Ya tienes un plan activo.');
        }
        final promo = await _promoSettings();
        final plus = plan == SubscriptionPlan.plus;
        // El descuento del primer mes es del plan mensual y solo si nunca se había suscrito.
        final first = current == null && !plus;
        await _subscriptionRef.set({
          'status': 'active',
          'plan': plan,
          'paid_cents': plus ? promo.plusPriceCents : (first ? promo.firstMonthCents : promo.monthlyPriceCents),
          'first_month_discount': first,
          'current_period_end':
              Timestamp.fromDate(DateTime.now().add(const Duration(days: Promotions.periodDays))),
          'updated_at': FieldValue.serverTimestamp(),
        });
      });

  @override
  Future<String?> cancelSubscription() => _write(() async {
        if (_toSubscription(await _subscriptionRef.get()) == null) {
          throw StateError('No tienes una suscripción.');
        }
        await _subscriptionRef.update({'status': 'canceled', 'updated_at': FieldValue.serverTimestamp()});
      });

  // ------------------------------------------------------ Pagos (admin)

  Purchase _toPurchase(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    final created = data['created_at'];
    return Purchase(
      id: d.id,
      totalCents: (data['total_cents'] as num?)?.toInt() ?? 0,
      status: (data['status'] as String?) ?? 'completed',
      createdAt: created is Timestamp ? created.toDate() : DateTime.now(),
      items: [
        for (final item in (data['items'] as List? ?? []))
          PurchaseItem.fromJson(Map<String, dynamic>.from(item as Map)),
      ],
      shipping: ShippingInfo.fromJson(data['shipping']),
    );
  }

  @override
  Future<ApiResult<List<StudentPurchase>>> fetchAllPurchases() => _read(() async {
        _requireAdmin();
        final students = (await _db.collection('users').get()).docs.map((d) => Profile.fromJson(_json(d)));
        final lists = await Future.wait(students.map((s) async => [
              for (final d in (await _db.collection('users').doc(s.id).collection('purchases').get()).docs)
                StudentPurchase(s, _toPurchase(d)),
            ]));
        return lists.expand((l) => l).toList()
          ..sort((a, b) => b.purchase.createdAt.compareTo(a.purchase.createdAt));
      }, []);

  @override
  Future<ApiResult<List<StudentSubscription>>> fetchAllSubscriptions() => _read(() async {
        _requireAdmin();
        // Las administradoras ya tienen acceso a todo: no se listan.
        final students =
            (await _db.collection('users').get()).docs.map((d) => Profile.fromJson(_json(d))).where((p) => !p.isAdmin);
        final all = await Future.wait(students.map((s) async => StudentSubscription(
              s,
              _toSubscription(await _db.collection('users').doc(s.id).collection('subscription').doc('current').get()),
            )));
        return all..sort((a, b) => a.student.email.compareTo(b.student.email));
      }, []);

  @override
  Future<String?> setSubscriptionAccess(String uid, bool active) => _write(() async {
        _requireAdmin();
        final userRef = _db.collection('users').doc(uid);
        if (!(await userRef.get()).exists) throw StateError('Alumno no encontrado.');
        final ref = userRef.collection('subscription').doc('current');
        final current = _toSubscription(await ref.get());
        final now = DateTime.now();
        await ref.set({
          'status': active ? 'active' : 'canceled',
          'paid_cents': active ? 0 : (current?.paidCents ?? 0),
          'first_month_discount': current?.firstMonthDiscount ?? false,
          'plan': current?.plan ?? SubscriptionPlan.monthly,
          // Cancelar desde administración corta el acceso ahora mismo.
          'current_period_end':
              Timestamp.fromDate(active ? now.add(const Duration(days: Promotions.periodDays)) : now),
          'updated_at': FieldValue.serverTimestamp(),
          'updated_by': _uid,
        });
      });

  /// Compras simuladas registradas al pagar.
  @override
  Future<ApiResult<List<Purchase>>> fetchPurchases() async {
    if (currentUser == null) return const ApiResult([]);
    return _read(() async {
      final docs = await _db.collection('users').doc(_uid).collection('purchases').get();
      return docs.docs.map((d) {
        final data = d.data();
        final created = data['created_at'];
        return Purchase(
          id: d.id,
          totalCents: (data['total_cents'] as num?)?.toInt() ?? 0,
          status: (data['status'] as String?) ?? 'completed',
          createdAt: created is Timestamp ? created.toDate() : DateTime.now(),
          items: [
            for (final item in (data['items'] as List? ?? []))
              PurchaseItem.fromJson(Map<String, dynamic>.from(item as Map)),
          ],
          shipping: ShippingInfo.fromJson(data['shipping']),
        );
      }).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }, []);
  }

  @override
  Future<ApiResult<List<Profile>>> fetchStudents() => _read(() async {
        _requireAdmin();
        return (await _db.collection('users').get())
            .docs
            .map((d) => Profile.fromJson(_json(d)))
            .toList()
          ..sort((a, b) => a.email.compareTo(b.email));
      }, []);
  @override
  Future<ApiResult<List<String>>> fetchStudentEnrollments(String uid) async {
    if (!_admin) return const ApiResult([], 'No autorizado.');
    return _enrollments(uid);
  }

  @override
  Future<ApiResult<Subscription?>> fetchStudentSubscription(String uid) => _read<Subscription?>(() async {
        _requireAdmin();
        return _toSubscription(await _db.collection('users').doc(uid).collection('subscription').doc('current').get());
      }, null);

  @override
  Future<ApiResult<List<String>>> fetchAccessRequests(String uid) =>
      _read(() async {
        if (!_admin && uid != _uid) throw StateError('No autorizado.');
        return (await _db
                .collection('users')
                .doc(uid)
                .collection('requests')
                .where('status', isEqualTo: 'pending')
                .get())
            .docs
            .map((d) => d.id)
            .toList();
      }, []);
  @override
  Future<String?> setCourseAccess(String uid, String courseId, bool active) =>
      _write(() async {
        _requireAdmin();
        final userRef = _db.collection('users').doc(uid);
        if (!(await userRef.get()).exists) {
          throw StateError('Alumno no encontrado.');
        }
        if (!(await _db.collection('courses').doc(courseId).get()).exists) {
          throw StateError('Curso no encontrado.');
        }
        final request = userRef.collection('requests').doc(courseId);
        final requestExists = (await request.get()).exists;
        final batch = _db.batch();
        batch.set(userRef.collection('enrollments').doc(courseId), {
          'active': active,
          'updated_at': FieldValue.serverTimestamp(),
          'updated_by': _uid,
        });
        if (requestExists) {
          batch.update(request, {
            'status': active ? 'approved' : 'rejected',
            'updated_at': FieldValue.serverTimestamp()
          });
        }
        await batch.commit();
      });

  Future<ApiResult<String>> _save(
          String collection, String id, Map<String, dynamic> data) =>
      _read(() async {
        _requireAdmin();
        final ref = id.isEmpty
            ? _db.collection(collection).doc()
            : _db.collection(collection).doc(id);
        await ref.set({...data}..remove('id'));
        return ref.id;
      }, '');
  @override
  Future<ApiResult<String>> saveInstructor(Instructor instructor) =>
      _save('instructors', instructor.id, instructor.toJson());
  @override
  Future<ApiResult<String>> saveCourse(Course course) =>
      _save('courses', course.id, course.toJson());
  @override
  Future<ApiResult<String>> saveModule(CourseModule module) =>
      _save('modules', module.id, module.toJson());
  @override
  Future<ApiResult<String>> savePackage(
          CoursePackage package, List<String> courseIds) =>
      _save('packages', package.id,
          {...package.toJson(), 'course_ids': courseIds.toSet().toList()});
  @override
  Future<ApiResult<String>> saveLesson(Lesson lesson) => _read(() async {
        _requireAdmin();
        final module =
            await _db.collection('modules').doc(lesson.moduleId).get();
        if (!module.exists) throw StateError('Módulo no encontrado.');
        final ref = lesson.id.isEmpty
            ? _db.collection('lessons').doc()
            : _db.collection('lessons').doc(lesson.id);
        final courseId = module.data()!['course_id'];
        final data = {...lesson.toJson(), 'course_id': courseId}
          ..remove('id')
          ..remove('video_url');
        final batch = _db.batch();
        batch.set(ref, data);
        batch.set(_db.collection('lesson_videos').doc(ref.id),
            {'course_id': courseId, 'video_url': lesson.videoUrl ?? ''});
        await batch.commit();
        return ref.id;
      }, '');

  void _checkBatchSize(int operations) {
    if (operations > 450) {
      throw StateError(
          'Esta operación requiere dividir el contenido. Contacta con soporte.');
    }
  }

  @override
  Future<String?> deleteLesson(String id) => _write(() async {
        _requireAdmin();
        final batch = _db.batch();
        batch.delete(_db.collection('lessons').doc(id));
        batch.delete(_db.collection('lesson_videos').doc(id));
        await batch.commit();
      });
  @override
  Future<String?> deleteModule(String id) => _write(() async {
        _requireAdmin();
        final lessons = await _db
            .collection('lessons')
            .where('module_id', isEqualTo: id)
            .get();
        _checkBatchSize(1 + 2 * lessons.docs.length);
        final batch = _db.batch();
        for (final lesson in lessons.docs) {
          batch.delete(lesson.reference);
          batch.delete(_db.collection('lesson_videos').doc(lesson.id));
        }
        batch.delete(_db.collection('modules').doc(id));
        await batch.commit();
      });
  @override
  Future<String?> deleteCourse(String id) => _write(() async {
        _requireAdmin();
        final modules = await _db
            .collection('modules')
            .where('course_id', isEqualTo: id)
            .get();
        final lessons = await _db
            .collection('lessons')
            .where('course_id', isEqualTo: id)
            .get();
        final packages = await _db
            .collection('packages')
            .where('course_ids', arrayContains: id)
            .get();
        _checkBatchSize(1 +
            modules.docs.length +
            2 * lessons.docs.length +
            packages.docs.length);
        final batch = _db.batch();
        for (final doc in modules.docs) {
          batch.delete(doc.reference);
        }
        for (final doc in lessons.docs) {
          batch.delete(doc.reference);
          batch.delete(_db.collection('lesson_videos').doc(doc.id));
        }
        for (final doc in packages.docs) {
          batch.update(doc.reference, {
            'course_ids': FieldValue.arrayRemove([id])
          });
        }
        batch.delete(_db.collection('courses').doc(id));
        await batch.commit();
      });
  @override
  Future<String?> deleteInstructor(String id) => _write(() async {
        _requireAdmin();
        final courses = await _db
            .collection('courses')
            .where('instructor_id', isEqualTo: id)
            .get();
        _checkBatchSize(courses.docs.length + 1);
        final batch = _db.batch();
        for (final doc in courses.docs) {
          batch.update(doc.reference, {'instructor_id': null});
        }
        batch.delete(_db.collection('instructors').doc(id));
        await batch.commit();
      });
  @override
  Future<String?> deletePackage(String id) => _write(() async {
        _requireAdmin();
        await _db.collection('packages').doc(id).delete();
      });

  @override
  Future<String?> importDemoCatalog() => _write(() async {
        _requireAdmin();
        final data =
            jsonDecode(await rootBundle.loadString('assets/data/catalog.json'))
                as Map<String, dynamic>;
        final records = <String, Map<String, dynamic>>{};
        for (final table in [
          'instructors',
          'courses',
          'modules',
          'lessons',
          'packages'
        ]) {
          for (final raw in data[table] as List) {
            final row = Map<String, dynamic>.from(raw as Map);
            final id = row.remove('id') as String;
            if (table == 'courses') {
              row['is_published'] =
                  false; // Review sample content before publishing.
            }
            if (table == 'lessons') {
              final module = (data['modules'] as List)
                  .firstWhere((m) => m['id'] == row['module_id']);
              row['course_id'] = module['course_id'];
              records['lesson_videos/$id'] = {
                'course_id': module['course_id'],
                'video_url': row.remove('video_url') ?? ''
              };
            }
            if (table == 'packages') {
              row['course_ids'] = (data['package_courses'] as List)
                  .where((l) => l['package_id'] == id)
                  .map((l) => l['course_id'])
                  .toList();
            }
            records['$table/$id'] = row;
          }
        }
        _checkBatchSize(records.length);
        await _db.runTransaction((tx) async {
          final existing = <String>{};
          for (final path in records.keys) {
            if ((await tx.get(_db.doc(path))).exists) existing.add(path);
          }
          for (final entry in records.entries) {
            if (!existing.contains(entry.key)) {
              tx.set(_db.doc(entry.key), entry.value);
            }
          }
        });
      });

  @override
  Future<void> dispose() async {
    ++_generation;
    await _authSubscription?.cancel();
    await _profileSubscription?.cancel();
    await _events.close();
    await super.dispose();
  }
}
