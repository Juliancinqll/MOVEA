import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/promotions.dart';
import '../services/api.dart';
import '../state/auth_controller.dart';
import '../state/library_controller.dart';
import '../state/promo_controller.dart';
import '../state/ui_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

/// Planes: clase individual, plan mensual y Movea Plus.
class PlansPage extends StatefulWidget {
  const PlansPage({super.key});

  @override
  State<PlansPage> createState() => _PlansPageState();
}

class _PlansPageState extends State<PlansPage> {
  bool _busy = false;
  String? _error;

  /// Precio de la clase más barata del catálogo, para el "desde" de la clase individual.
  int _singleFromCents = Promotions.singleClassCents;

  @override
  void initState() {
    super.initState();
    _loadCoursePrice();
  }

  Future<void> _loadCoursePrice() async {
    final res = await Api.fetchCourses();
    if (!mounted) return;
    final prices = res.data.map((c) => c.priceCents).where((p) => p > 0);
    if (prices.isNotEmpty) setState(() => _singleFromCents = prices.reduce((a, b) => a < b ? a : b));
  }

  Future<void> _run(Future<String?> Function() action, String doneMessage) async {
    final library = context.read<LibraryController>();
    final ui = context.read<UiController>();
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await action();
    if (error == null) {
      await library.refresh();
      ui.showToast(doneMessage);
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final library = context.watch<LibraryController>();
    final promo = context.watch<PromoController>().settings;
    final sub = library.subscription;
    final loggedIn = auth.isLoggedIn;
    final mobile = Breakpoints.isMobile(context);
    final activeNow = sub != null && sub.isActive && !sub.canceled;
    final firstTime = sub == null;
    final discounted = firstTime && promo.firstMonthPercentOff > 0;
    final freeEligible = promo.firstFreeEnabled && (!loggedIn || library.firstFreeEligible);

    String monthlyDone() => discounted
        ? '¡Plan mensual activado con ${promo.firstMonthPercentOff}% de descuento en tu primer mes!'
        : '¡Plan mensual activado! Ya tienes acceso a todos los cursos.';

    Widget subscribeButton(String plan, {required bool light}) {
      final isCurrent = activeNow && sub.plan == plan;
      final label = isCurrent
          ? 'Tu plan actual'
          : activeNow
              ? 'Ya tienes un plan activo'
              : !loggedIn
                  ? 'Inicia sesión para suscribirte'
                  : sub == null
                      ? (plan == SubscriptionPlan.plus ? 'Elegir Movea Plus' : 'Elegir plan mensual')
                      : 'Renovar plan';
      return MoveaButton(
        label: label,
        icon: activeNow ? null : LucideIcons.arrowRight,
        variant: light ? MoveaButtonVariant.light : MoveaButtonVariant.dark,
        fullWidth: true,
        loading: _busy,
        onPressed: activeNow
            ? null
            : () {
                if (!loggedIn) {
                  context.go('/auth');
                  return;
                }
                _run(
                  () => Api.subscribe(plan: plan),
                  plan == SubscriptionPlan.plus
                      ? '¡Movea Plus activado! Ya tienes acceso a todos los cursos.'
                      : monthlyDone(),
                );
              },
      );
    }

    final cards = [
      _PlanCard(
        fill: !mobile,
        name: 'Clase individual',
        tagline: 'Para probar un estilo o empezar',
        content: '1 clase en video, a tu elección',
        price: formatPrice(_singleFromCents),
        pricePrefix: 'desde',
        promotion: freeEligible ? 'Primera clase gratis' : null,
        background: AppColors.cardRose,
        foreground: const Color(0xFF621D38),
        label: AppColors.rose,
        action: MoveaButton(
          label: 'Elegir mi clase',
          icon: LucideIcons.arrowRight,
          variant: MoveaButtonVariant.dark,
          fullWidth: true,
          onPressed: () => context.go('/catalog'),
        ),
      ),
      _PlanCard(
        fill: !mobile,
        name: 'Plan mensual',
        tagline: 'Todo el catálogo, a tu ritmo',
        content: 'Clases y coreografías del mes en todos los estilos',
        price: formatPrice(discounted && !activeNow ? promo.firstMonthCents : promo.monthlyPriceCents),
        priceSuffix: discounted && !activeNow ? 'el primer mes' : 'al mes',
        priceNote: discounted && !activeNow ? 'Luego ${formatPrice(promo.monthlyPriceCents)} al mes' : null,
        promotion: discounted && !activeNow ? 'Descuento en el primer mes (${promo.firstMonthPercentOff}%)' : null,
        background: AppColors.cardWine,
        foreground: Colors.white,
        label: AppColors.pastel,
        action: subscribeButton(SubscriptionPlan.monthly, light: true),
      ),
      _PlanCard(
        fill: !mobile,
        name: 'Movea Plus',
        tagline: 'Clases y ropa o accesorios',
        content: 'Suscripción mensual y 1 prenda o accesorio de la tienda',
        price: formatPrice(promo.plusPriceCents),
        priceSuffix: 'al mes',
        promotion: 'Paquete de clases y productos',
        background: AppColors.wineDeep,
        foreground: Colors.white,
        titleColor: AppColors.pastel,
        label: AppColors.pinkEmJoin,
        action: subscribeButton(SubscriptionPlan.plus, light: true),
      ),
    ];

    return SectionWrap(
      padding: const EdgeInsets.only(top: 50, bottom: 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Kicker('Planes'),
          const SizedBox(height: 20),
          EmTitle(const [('Elige tu\n', false), ('plan.', true)], size: clampVw(context, 41, 5, 66)),
          const SizedBox(height: 18),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Text(
              'Empieza con una clase, suscríbete a todo el catálogo o llévate el paquete completo con tu prenda.',
              style: AppText.sans(size: 14, color: AppColors.mutedAlt, height: 1.6),
            ),
          ),
          const SizedBox(height: 36),
          if (sub != null && sub.isActive) ...[
            _CurrentPlan(
              sub: sub,
              busy: _busy,
              onCancel: () => _run(Api.cancelSubscription, 'Plan cancelado.'),
              onReactivate: () => _run(() => Api.subscribe(plan: sub.plan), 'Plan reactivado.'),
            ),
            const SizedBox(height: 24),
          ],
          if (mobile)
            Column(children: [
              for (var i = 0; i < cards.length; i++) ...[if (i > 0) const SizedBox(height: 16), cards[i]],
            ])
          else
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < cards.length; i++) ...[
                    if (i > 0) const SizedBox(width: 20),
                    Expanded(child: cards[i]),
                  ],
                ],
              ),
            ),
          if (_error != null)
            Container(
              margin: const EdgeInsets.only(top: 16),
              padding: const EdgeInsets.all(12),
              color: AppColors.errorBg,
              child: Text(_error!, style: AppText.sans(size: 11, color: AppColors.rose)),
            ),
          const SizedBox(height: 22),
          Text(
            'Pago simulado · no se cobra nada. Los planes no se renuevan solos. '
            'Con Movea Plus, la escuela coordina contigo la entrega de tu prenda o accesorio.',
            style: AppText.sans(size: 10, color: AppColors.mutedSoft, height: 1.6),
          ),
        ],
      ),
    );
  }
}

/// Una tarjeta de plan: nombre, contenido, precio y promoción, con su botón al pie.
class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.name,
    required this.tagline,
    required this.content,
    required this.price,
    required this.background,
    required this.foreground,
    required this.label,
    required this.action,
    this.fill = false,
    this.titleColor,
    this.pricePrefix,
    this.priceSuffix,
    this.priceNote,
    this.promotion,
  });

  final String name;
  final String tagline;
  final String content;
  final String price;
  final String? pricePrefix;
  final String? priceSuffix;
  final String? priceNote;
  final String? promotion;
  final Color background;
  final Color foreground;
  final Color? titleColor;
  final Color label;
  final Widget action;

  /// true cuando la tarjeta tiene altura acotada (misma altura que sus vecinas).
  final bool fill;

  @override
  Widget build(BuildContext context) {
    Widget block(String title, Widget body) => Padding(
          padding: const EdgeInsets.only(top: 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title.toUpperCase(), style: AppText.kicker(color: label)),
              const SizedBox(height: 8),
              body,
            ],
          ),
        );

    return Container(
      color: background,
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: AppText.serif(size: 28, color: titleColor ?? foreground, height: 1.1)),
          const SizedBox(height: 8),
          Opacity(opacity: 0.75, child: Text(tagline, style: AppText.sans(size: 12, color: foreground))),
          block('Contenido', Text(content, style: AppText.sans(size: 14, color: foreground, height: 1.5))),
          block(
            'Precio',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 8,
                  children: [
                    if (pricePrefix != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(pricePrefix!, style: AppText.sans(size: 12, color: foreground)),
                      ),
                    Text(price, style: AppText.serif(size: 40, color: titleColor ?? foreground, height: 1.1)),
                    if (priceSuffix != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(priceSuffix!, style: AppText.sans(size: 12, color: foreground)),
                      ),
                  ],
                ),
                if (priceNote != null) ...[
                  const SizedBox(height: 4),
                  Opacity(opacity: 0.8, child: Text(priceNote!, style: AppText.sans(size: 12, color: foreground))),
                ],
              ],
            ),
          ),
          if (promotion != null)
            block('Promoción', Text(promotion!, style: AppText.sans(size: 14, color: foreground, height: 1.5))),
          // En escritorio las tarjetas miden lo mismo y el botón queda abajo; en móvil (altura libre) no hay Spacer.
          if (fill) const Spacer() else const SizedBox(height: 0),
          const SizedBox(height: 28),
          action,
        ],
      ),
    );
  }
}

/// Estado del plan de la alumna: cuál es, hasta cuándo, y cancelar o reactivar.
class _CurrentPlan extends StatelessWidget {
  const _CurrentPlan({required this.sub, required this.busy, required this.onCancel, required this.onReactivate});

  final Subscription sub;
  final bool busy;
  final VoidCallback onCancel;
  final VoidCallback onReactivate;

  @override
  Widget build(BuildContext context) {
    final plan = SubscriptionPlan.label(sub.plan);
    final text = sub.canceled
        ? '$plan cancelado. Tienes acceso hasta el ${formatDate(sub.currentPeriodEnd)}.'
        : '$plan activo. Vence el ${formatDate(sub.currentPeriodEnd)}.';
    return Container(
      padding: const EdgeInsets.all(20),
      color: AppColors.surface,
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        spacing: 20,
        runSpacing: 14,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(LucideIcons.checkCircle2, size: 16, color: AppColors.rose),
            const SizedBox(width: 10),
            Flexible(child: Text(text, style: AppText.sans(size: 13, color: AppColors.wine))),
          ]),
          sub.canceled
              ? MoveaButton(
                  label: 'Reactivar $plan',
                  variant: MoveaButtonVariant.dark,
                  loading: busy,
                  onPressed: onReactivate,
                )
              : MoveaButton(
                  label: 'Cancelar plan',
                  variant: MoveaButtonVariant.light,
                  loading: busy,
                  onPressed: onCancel,
                ),
        ],
      ),
    );
  }
}
