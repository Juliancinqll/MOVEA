import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/promotions.dart';
import '../state/cart_controller.dart';
import '../state/library_controller.dart';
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
