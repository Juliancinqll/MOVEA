import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../services/api.dart';
import '../state/auth_controller.dart';
import '../state/library_controller.dart';
import '../state/promo_controller.dart';
import '../state/ui_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

const _benefits = [
  'Acceso a todos los cursos del catálogo',
  'Nuevas coreografías cada mes',
  'Cancela cuando quieras',
];

/// Suscripción mensual con el primer mes rebajado.
class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({super.key});

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  bool _busy = false;
  String? _error;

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
    final active = sub != null && sub.isActive;
    final firstTime = sub == null;
    final discounted = firstTime && promo.firstMonthPercentOff > 0;
    final price = firstTime ? promo.firstMonthCents : promo.monthlyPriceCents;

    return SectionWrap(
      padding: const EdgeInsets.only(top: 50, bottom: 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Kicker('Suscripción mensual'),
          const SizedBox(height: 20),
          EmTitle(const [('Baila a tu\n', false), ('ritmo.', true)], size: clampVw(context, 41, 5, 66)),
          const SizedBox(height: 44),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Container(
              padding: EdgeInsets.all(Breakpoints.isMobile(context) ? 22 : 32),
              color: AppColors.surface,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (discounted && !active)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      color: AppColors.cardRose,
                      child: Text('${promo.firstMonthPercentOff}% DE DESCUENTO EN TU PRIMER MES',
                          style: AppText.sans(size: 10, color: AppColors.rose)),
                    ),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: 10,
                    children: [
                      Text(formatPrice(price), style: AppText.serif(size: 44, color: AppColors.wine)),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(discounted ? 'el primer mes' : 'al mes',
                            style: AppText.sans(size: 13, color: AppColors.mutedSoft)),
                      ),
                    ],
                  ),
                  if (discounted)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('Luego ${formatPrice(promo.monthlyPriceCents)} al mes',
                          style: AppText.sans(size: 13, color: AppColors.muted)),
                    ),
                  const SizedBox(height: 24),
                  for (final b in _benefits)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(children: [
                        const Icon(LucideIcons.check, size: 15, color: AppColors.rose),
                        const SizedBox(width: 10),
                        Flexible(child: Text(b, style: AppText.sans(size: 14, color: AppColors.text))),
                      ]),
                    ),
                  const SizedBox(height: 14),
                  if (active) ...[
                    Text(
                      sub.canceled
                          ? 'Cancelada. Tienes acceso hasta el ${formatDate(sub.currentPeriodEnd)}.'
                          : 'Suscripción activa. Vence el ${formatDate(sub.currentPeriodEnd)}.',
                      style: AppText.sans(size: 13, color: AppColors.wine),
                    ),
                    const SizedBox(height: 16),
                    if (sub.canceled)
                      MoveaButton(
                        label: 'Reactivar por ${formatPrice(promo.monthlyPriceCents)}',
                        variant: MoveaButtonVariant.dark,
                        loading: _busy,
                        onPressed: () => _run(Api.subscribe, 'Suscripción reactivada.'),
                      )
                    else
                      MoveaButton(
                        label: 'Cancelar suscripción',
                        variant: MoveaButtonVariant.light,
                        loading: _busy,
                        onPressed: () => _run(Api.cancelSubscription, 'Suscripción cancelada.'),
                      ),
                  ] else
                    MoveaButton(
                      label: !auth.isLoggedIn
                          ? 'Inicia sesión para suscribirte'
                          : firstTime
                              ? 'Suscribirme'
                              : 'Renovar suscripción',
                      icon: LucideIcons.arrowRight,
                      variant: MoveaButtonVariant.dark,
                      loading: _busy,
                      onPressed: () {
                        if (!auth.isLoggedIn) {
                          context.go('/auth');
                          return;
                        }
                        _run(Api.subscribe, '¡Suscripción activada! Ya tienes acceso a todos los cursos.');
                      },
                    ),
                  if (_error != null)
                    Container(
                      margin: const EdgeInsets.only(top: 16),
                      padding: const EdgeInsets.all(12),
                      color: AppColors.errorBg,
                      child: Text(_error!, style: AppText.sans(size: 11, color: AppColors.rose)),
                    ),
                  const SizedBox(height: 16),
                  Text('Pago simulado · no se cobra nada. No se renueva sola.',
                      style: AppText.sans(size: 10, color: AppColors.mutedSoft)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
