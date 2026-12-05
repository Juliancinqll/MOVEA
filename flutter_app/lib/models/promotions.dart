import 'dart:ui' show Color;

import 'models.dart';

/// Valores POR DEFECTO de las promociones. Los valores reales los edita administración
/// en Administración → Promociones (se guardan en Firestore, `settings/promotions`).
class Promotions {
  Promotions._();

  /// Plan mensual, en céntimos (S/ 29.90).
  static const monthlyPlanCents = 2990;

  /// Movea Plus: suscripción + 1 prenda o accesorio de la tienda (S/ 59.90).
  static const plusPlanCents = 5990;

  /// Precio mínimo sugerido de una clase individual (S/ 19.90), si el catálogo aún no carga.
  static const singleClassCents = 1990;

  /// Descuento del primer mes de la suscripción.
  static const firstMonthPercentOff = 50;

  /// Precio del primer mes del plan mensual (S/ 14.95).
  static const firstMonthCents = monthlyPlanCents * (100 - firstMonthPercentOff) ~/ 100;

  /// Duración de cada periodo pagado.
  static const periodDays = 30;
}

/// Planes de suscripción. Los dos dan acceso a todos los cursos; Plus además incluye
/// una prenda o accesorio de la tienda.
class SubscriptionPlan {
  SubscriptionPlan._();
  static const monthly = 'monthly';
  static const plus = 'plus';
  static const all = {monthly, plus};

  static String label(String plan) => plan == plus ? 'Movea Plus' : 'Plan mensual';
}

/// Suscripción: acceso a todos los cursos mientras esté vigente.
/// El cobro es simulado y no se renueva solo: al vencer hay que renovarla.
class Subscription {
  final String status; // 'active' | 'canceled'
  final DateTime currentPeriodEnd;
  final int paidCents;
  final bool firstMonthDiscount;

  /// [SubscriptionPlan.monthly] | [SubscriptionPlan.plus]. Las anteriores a los planes son mensuales.
  final String plan;

  const Subscription({
    required this.status,
    required this.currentPeriodEnd,
    required this.paidCents,
    required this.firstMonthDiscount,
    this.plan = SubscriptionPlan.monthly,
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
    final subtotal = items.fold<int>(0, (s, i) => s + i.lineCents);
    if (!firstFreeEligible) return CartPricing(subtotalCents: subtotal);
    final free = items
        .where((i) => i.itemType == 'course' && !(owns?.call(i.itemId) ?? false))
        .firstOrNull;
    if (free == null) return CartPricing(subtotalCents: subtotal);
    return CartPricing(subtotalCents: subtotal, discountCents: free.priceCents, freeCourseId: free.itemId);
  }
}

// ---------------------------------------------------------------------------
// Configuración editable desde Administración
// ---------------------------------------------------------------------------

/// Tarjeta de promoción de la página de inicio.
class PromoCardConfig {
  final bool enabled;
  final String title; // admite saltos de línea
  final String text; // admite {precio} = precio del primer mes de la suscripción
  final String action;
  final String link; // '/catalog' | '/subscription'
  final String background; // '#RRGGBB'
  final String brand;
  final String titleColor;
  final String textColor;

  const PromoCardConfig({
    this.enabled = true,
    required this.title,
    required this.text,
    required this.action,
    required this.link,
    required this.background,
    required this.brand,
    required this.titleColor,
    required this.textColor,
  });

  static const links = {'/catalog': 'Catálogo', '/subscription': 'Planes'};

  PromoCardConfig copyWith({
    bool? enabled,
    String? title,
    String? text,
    String? action,
    String? link,
    String? background,
    String? brand,
    String? titleColor,
    String? textColor,
  }) =>
      PromoCardConfig(
        enabled: enabled ?? this.enabled,
        title: title ?? this.title,
        text: text ?? this.text,
        action: action ?? this.action,
        link: link ?? this.link,
        background: background ?? this.background,
        brand: brand ?? this.brand,
        titleColor: titleColor ?? this.titleColor,
        textColor: textColor ?? this.textColor,
      );

  /// Texto final, con {precio} sustituido.
  String renderText(String price) => text.replaceAll('{precio}', price);

  static final _hex = RegExp(r'^#[0-9A-Fa-f]{6}$');
  static bool isHex(String v) => _hex.hasMatch(v);

  /// '#RRGGBB' → Color. Si no es válido devuelve [fallback].
  static Color color(String hex, [Color fallback = const Color(0xFF000000)]) =>
      isHex(hex) ? Color(0xFF000000 | int.parse(hex.substring(1), radix: 16)) : fallback;
}

/// Todo lo que administración puede cambiar de las promociones.
class PromoSettings {
  /// Plan mensual, en céntimos.
  final int monthlyPriceCents;

  /// Movea Plus (suscripción + prenda o accesorio), en céntimos.
  final int plusPriceCents;

  /// 0–100. 0 = el primer mes cuesta lo mismo.
  final int firstMonthPercentOff;

  /// Si es falso, la primera compra no regala ningún curso.
  final bool firstFreeEnabled;

  final PromoCardConfig freeCard;
  final PromoCardConfig monthCard;

  const PromoSettings({
    required this.monthlyPriceCents,
    this.plusPriceCents = Promotions.plusPlanCents,
    required this.firstMonthPercentOff,
    required this.firstFreeEnabled,
    required this.freeCard,
    required this.monthCard,
  });

  int get firstMonthCents => monthlyPriceCents * (100 - firstMonthPercentOff) ~/ 100;

  static const defaults = PromoSettings(
    monthlyPriceCents: Promotions.monthlyPlanCents,
    firstMonthPercentOff: Promotions.firstMonthPercentOff,
    firstFreeEnabled: true,
    freeCard: PromoCardConfig(
      title: 'PRIMERA\nCLASE\nGRATIS',
      text: 'Elige tu estilo y empieza hoy.',
      action: 'Elegir mi curso',
      link: '/catalog',
      // Paleta de marca: Pastel #E8CFE3 con texto Vino #6B1E3A.
      background: '#E8CFE3',
      brand: '#6B1E3A',
      titleColor: '#6B1E3A',
      textColor: '#6B1E3A',
    ),
    monthCard: PromoCardConfig(
      title: 'TU PRIMER\nMES CON\nDESCUENTO',
      text: 'Suscríbete y baila a tu ritmo por {precio} el primer mes.',
      action: 'Ver planes',
      link: '/subscription',
      // Vino #6B1E3A con títulos Pastel #E8CFE3 y texto Blanco.
      background: '#6B1E3A',
      brand: '#E8CFE3',
      titleColor: '#E8CFE3',
      textColor: '#FFFFFF',
    ),
  );

  PromoSettings copyWith({
    int? monthlyPriceCents,
    int? plusPriceCents,
    int? firstMonthPercentOff,
    bool? firstFreeEnabled,
    PromoCardConfig? freeCard,
    PromoCardConfig? monthCard,
  }) =>
      PromoSettings(
        monthlyPriceCents: monthlyPriceCents ?? this.monthlyPriceCents,
        plusPriceCents: plusPriceCents ?? this.plusPriceCents,
        firstMonthPercentOff: firstMonthPercentOff ?? this.firstMonthPercentOff,
        firstFreeEnabled: firstFreeEnabled ?? this.firstFreeEnabled,
        freeCard: freeCard ?? this.freeCard,
        monthCard: monthCard ?? this.monthCard,
      );

  /// Primer error de validación para mostrar a la administradora, o null si todo está bien.
  String? validate() {
    if (monthlyPriceCents < 100 || monthlyPriceCents > 1000000) return 'El plan mensual debe costar entre 1 y 10000.';
    if (plusPriceCents < 100 || plusPriceCents > 1000000) return 'Movea Plus debe costar entre 1 y 10000.';
    if (firstMonthPercentOff < 0 || firstMonthPercentOff > 100) return 'El descuento va de 0 a 100%.';
    for (final (name, c) in [('gratis', freeCard), ('suscripción', monthCard)]) {
      if (c.title.trim().isEmpty || c.title.length > 120) return 'El título de la tarjeta $name es obligatorio (máx. 120).';
      if (c.text.length > 200) return 'El texto de la tarjeta $name es muy largo (máx. 200).';
      if (c.action.trim().isEmpty || c.action.length > 40) return 'El botón de la tarjeta $name es obligatorio (máx. 40).';
      if (!PromoCardConfig.links.containsKey(c.link)) return 'Enlace no válido en la tarjeta $name.';
      for (final hex in [c.background, c.brand, c.titleColor, c.textColor]) {
        if (!PromoCardConfig.isHex(hex)) return 'Color no válido en la tarjeta $name: usa el formato #RRGGBB.';
      }
    }
    return null;
  }

  Map<String, dynamic> toJson() {
    Map<String, dynamic> card(String p, PromoCardConfig c) => {
          '${p}_enabled': c.enabled,
          '${p}_title': c.title,
          '${p}_text': c.text,
          '${p}_action': c.action,
          '${p}_link': c.link,
          '${p}_bg': c.background,
          '${p}_brand': c.brand,
          '${p}_title_color': c.titleColor,
          '${p}_text_color': c.textColor,
        };
    return {
      'monthly_price_cents': monthlyPriceCents,
      'plus_price_cents': plusPriceCents,
      'first_month_percent_off': firstMonthPercentOff,
      'first_month_cents': firstMonthCents,
      'first_free_enabled': firstFreeEnabled,
      ...card('card1', freeCard),
      ...card('card2', monthCard),
    };
  }

  /// Lee un documento guardado; cualquier campo ausente o raro cae al valor por defecto.
  factory PromoSettings.fromJson(Map<String, dynamic>? j) {
    if (j == null) return defaults;
    String str(String k, String d) => j[k] is String ? j[k] as String : d;
    bool flag(String k, bool d) => j[k] is bool ? j[k] as bool : d;
    int num_(String k, int d) => j[k] is num ? (j[k] as num).toInt() : d;
    PromoCardConfig card(String p, PromoCardConfig d) => PromoCardConfig(
          enabled: flag('${p}_enabled', d.enabled),
          title: str('${p}_title', d.title),
          text: str('${p}_text', d.text),
          action: str('${p}_action', d.action),
          link: PromoCardConfig.links.containsKey(j['${p}_link']) ? j['${p}_link'] as String : d.link,
          background: str('${p}_bg', d.background),
          brand: str('${p}_brand', d.brand),
          titleColor: str('${p}_title_color', d.titleColor),
          textColor: str('${p}_text_color', d.textColor),
        );
    return PromoSettings(
      monthlyPriceCents: num_('monthly_price_cents', defaults.monthlyPriceCents),
      plusPriceCents: num_('plus_price_cents', defaults.plusPriceCents),
      firstMonthPercentOff: num_('first_month_percent_off', defaults.firstMonthPercentOff),
      firstFreeEnabled: flag('first_free_enabled', defaults.firstFreeEnabled),
      freeCard: card('card1', defaults.freeCard),
      monthCard: card('card2', defaults.monthCard),
    );
  }
}
