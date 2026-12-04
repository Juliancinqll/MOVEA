import 'models.dart';

/// Promociones de Móvea. Para cambiar precios o porcentajes edita SOLO este archivo
/// (y los mismos valores en `firestore.rules`, función `subscriptionPrice`).
class Promotions {
  Promotions._();

  /// Mensualidad completa, en céntimos (S/ 49.00).
  static const monthlyPlanCents = 4900;

  /// Descuento del primer mes de la suscripción.
  static const firstMonthPercentOff = 50;

  /// Precio del primer mes (S/ 24.50).
  static const firstMonthCents = monthlyPlanCents * (100 - firstMonthPercentOff) ~/ 100;

  /// Duración de cada periodo pagado.
  static const periodDays = 30;
}

/// Suscripción mensual: acceso a todos los cursos mientras esté vigente.
/// El cobro es simulado y no se renueva solo: al vencer hay que renovarla.
class Subscription {
  final String status; // 'active' | 'canceled'
  final DateTime currentPeriodEnd;
  final int paidCents;
  final bool firstMonthDiscount;

  const Subscription({
    required this.status,
    required this.currentPeriodEnd,
    required this.paidCents,
    required this.firstMonthDiscount,
  });

  /// Da acceso: pagada y dentro del periodo. Cancelada sigue valiendo hasta que termine el periodo.
  bool isActiveAt(DateTime now) => currentPeriodEnd.isAfter(now);
  bool get isActive => isActiveAt(DateTime.now());
  bool get canceled => status == 'canceled';
}

/// Compra de un alumno, para el panel de administración.
class StudentPurchase {
  final Profile student;
  final Purchase purchase;
  const StudentPurchase(this.student, this.purchase);
}

/// Estado de suscripción de un alumno (null = nunca se suscribió), para administración.
class StudentSubscription {
  final Profile student;
  final Subscription? subscription;
  const StudentSubscription(this.student, this.subscription);
}

/// Resultado de aplicar "Primera clase gratis" a un carrito.
class CartPricing {
  final int subtotalCents;
  final int discountCents;

  /// Curso del carrito que sale gratis, o null si no hay promoción.
  final String? freeCourseId;

  const CartPricing({required this.subtotalCents, this.discountCents = 0, this.freeCourseId});

  int get totalCents => subtotalCents - discountCents;
  bool get hasPromo => freeCourseId != null;

  /// Primer curso (no paquete) del carrito que la alumna aún no tiene sale gratis,
  /// si [firstFreeEligible] (su primera compra). Es la misma regla que aplican
  /// los backends al pagar.
  static CartPricing compute(
    List<CartItem> items, {
    required bool firstFreeEligible,
    bool Function(String courseId)? owns,
  }) {
    final subtotal = items.fold<int>(0, (s, i) => s + i.priceCents);
    if (!firstFreeEligible) return CartPricing(subtotalCents: subtotal);
    final free = items
        .where((i) => i.itemType == 'course' && !(owns?.call(i.itemId) ?? false))
        .firstOrNull;
    if (free == null) return CartPricing(subtotalCents: subtotal);
    return CartPricing(subtotalCents: subtotal, discountCents: free.priceCents, freeCourseId: free.itemId);
  }
}
