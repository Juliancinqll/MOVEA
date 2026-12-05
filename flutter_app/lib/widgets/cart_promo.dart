import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/promotions.dart';
import '../state/auth_controller.dart';
import '../state/cart_controller.dart';
import '../state/library_controller.dart';
import '../state/promo_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';

/// Precio del carrito con la promoción "Primera clase gratis" aplicada.
/// Escucha el carrito y la biblioteca, así que reconstruye al cambiar cualquiera.
CartPricing watchCartPricing(BuildContext context) {
  final cart = context.watch<CartController>();
  final library = context.watch<LibraryController>();
  return CartPricing.compute(cart.items, firstFreeEligible: library.firstFreeEligible, owns: library.owns);
}

/// Línea "Primera clase gratis  −S/ 79.00". No ocupa espacio si no hay promoción.
class PromoDiscountRow extends StatelessWidget {
  const PromoDiscountRow(this.pricing, {super.key});
  final CartPricing pricing;

  @override
  Widget build(BuildContext context) {
    if (!pricing.hasPromo) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        children: [
          Text('Primera clase gratis', style: AppText.sans(size: 12, color: AppColors.rose)),
          const Spacer(),
          Text('−${formatPrice(pricing.discountCents)}', style: AppText.sans(size: 12, color: AppColors.rose)),
        ],
      ),
    );
  }
}

/// Aviso para quien aún no inició sesión: la promoción se asigna sola al pagar, solo en la primera compra.
class PromoGuestNote extends StatelessWidget {
  const PromoGuestNote({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final cart = context.watch<CartController>();
    final promo = context.watch<PromoController>().settings;
    final hasCourse = cart.items.any((i) => !i.isProduct);
    if (auth.isLoggedIn || !promo.firstFreeEnabled || !hasCourse) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(12),
      color: AppColors.cardRose,
      child: Text(
        'Si es tu primera compra, tu primer curso va gratis. Se aplica solo al pagar.',
        style: AppText.sans(size: 11, color: AppColors.wine, height: 1.5),
      ),
    );
  }
}
