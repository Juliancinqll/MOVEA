import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../models/promotions.dart';
import '../services/api.dart';
import 'auth_controller.dart';

/// "Biblioteca" de la usuaria: cursos comprados y progreso por clase.
/// Es global para que cualquier pantalla sepa si un curso ya es suyo
/// (evita añadir al carrito algo ya comprado) y muestre el avance.
class LibraryController extends ChangeNotifier {
  LibraryController(this._auth, {this.onRefreshed}) {
    _uid = _auth.profile?.id;
    _auth.addListener(_onAuthChanged);
    refresh();
  }

  final AuthController _auth;
  String? _uid;

  /// Se llama tras cada actualización correcta (la app lo usa para vaciar del carrito lo que ya es suyo).
  final void Function(LibraryController library)? onRefreshed;

  Set<String> enrolled = {};
  Map<String, LessonProgress> progress = {};

  /// Suscripción mensual (null si nunca se suscribió).
  Subscription? subscription;

  /// Primera compra pendiente: el primer curso sale gratis.
  bool firstFreeEligible = false;
  bool loaded = false;
  String? error;
  int _request = 0;
  bool _disposed = false;

  /// Primer mes con descuento pendiente: solo si nunca se ha suscrito.
  bool get firstMonthEligible => subscription == null;

  /// Suscripción vigente: da acceso a todos los cursos.
  bool get subscribed => subscription?.isActive ?? false;

  bool owns(String courseId) => subscribed || enrolled.contains(courseId);

  /// Cursos a los que tiene acceso entre [allIds] (todos, si está suscrita).
  Iterable<String> accessible(Iterable<String> allIds) => subscribed ? allIds : enrolled.where(allIds.contains);

  /// true si la usuaria ya tiene todos los cursos del paquete.
  bool ownsPackage(CoursePackage p) => p.courses.isNotEmpty && p.courses.every((c) => owns(c.id));

  void _onAuthChanged() {
    final uid = _auth.profile?.id;
    if (uid != _uid) {
      _uid = uid;
      enrolled = {};
      progress = {};
      subscription = null;
      firstFreeEligible = false;
      loaded = false;
      refresh();
    }
  }

  Future<void> refresh() async {
    final request = ++_request;
    error = null;
    if (_auth.profile == null) {
      enrolled = {};
      progress = {};
      subscription = null;
      firstFreeEligible = false;
      loaded = true;
      notifyListeners();
      return;
    }
    final (e, p, sub, eligible) = await (
      Api.fetchEnrolledCourseIds(),
      Api.fetchLessonProgress(),
      Api.fetchSubscription(),
      Api.isFirstPurchaseEligible(),
    ).wait;
    if (_disposed || request != _request) return;
    error = e.error ?? p.error ?? sub.error ?? eligible.error;
    enrolled = e.data.toSet();
    progress = Map.of(p.data);
    subscription = sub.data;
    firstFreeEligible = eligible.data;
    loaded = true;
    notifyListeners();
    if (error == null) onRefreshed?.call(this);
  }

  /// Guarda el progreso de una clase y actualiza la UI al momento.
  Future<String?> saveProgress(String lessonId, {required bool completed, required int positionSeconds}) async {
    final uid = _uid;
    final saveError = await Api.upsertProgress(lessonId, completed, positionSeconds);
    if (_disposed || uid != _uid) return saveError;
    if (saveError != null) {
      error = saveError;
      notifyListeners();
      return saveError;
    }
    error = null;
    progress[lessonId] = LessonProgress(
      completed: completed,
      positionSeconds: positionSeconds,
      updatedAt: DateTime.now(),
    );
    notifyListeners();
    return null;
  }

  /// Resumen de avance de un curso a partir de sus clases.
  CourseProgress progressFor(List<Lesson> lessons) {
    final done = lessons.where((l) => progress[l.id]?.completed ?? false).length;
    Lesson? last;
    DateTime? lastAt;
    for (final l in lessons) {
      final at = progress[l.id]?.updatedAt;
      if (at != null && (lastAt == null || at.isAfter(lastAt))) {
        lastAt = at;
        last = l;
      }
    }
    final firstPending = lessons.where((l) => !(progress[l.id]?.completed ?? false)).firstOrNull;
    return CourseProgress(
      total: lessons.length,
      completed: done,
      lastViewed: last,
      nextPending: firstPending,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    ++_request;
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}

class CourseProgress {
  final int total;
  final int completed;

  /// Última clase abierta (para "Continuar").
  final Lesson? lastViewed;

  /// Primera clase sin completar.
  final Lesson? nextPending;

  const CourseProgress({required this.total, required this.completed, this.lastViewed, this.nextPending});

  int get pending => total - completed;
  double get fraction => total == 0 ? 0 : completed / total;
  int get percent => (fraction * 100).round();

  /// Clase a la que lleva "Continuar": la última vista; si nunca abrió
  /// ninguna, la primera pendiente.
  Lesson? get resumeLesson => lastViewed ?? nextPending;
}
