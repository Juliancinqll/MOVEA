import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/api.dart';
import '../state/auth_controller.dart';
import '../state/cart_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import 'cart_checkout.dart';
import 'cart_promo.dart';
import 'common.dart';

/// Equivalente a src/components/CartDrawer.tsx (`.cart-drawer`)
class CartDrawer extends StatefulWidget {
  const CartDrawer({super.key});

  @override
  State<CartDrawer> createState() => _CartDrawerState();
}

class _CartDrawerState extends State<CartDrawer> {
  bool _checkingOut = false;
  String? _error;

  void _close() => Scaffold.maybeOf(context)?.closeEndDrawer();

  Future<void> _handleCheckout() async {
    // Los productos necesitan datos de envío: se completan en la página del carrito.
    if (context.read<CartController>().hasProducts && context.read<AuthController>().isLoggedIn) {
      _close();
      context.go('/cart');
      return;
    }
    setState(() {
      _checkingOut = true;
      _error = null;
    });
    final error = await submitCart(context, onLeave: _close);
    if (!mounted) return;
    setState(() {
      _checkingOut = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartController>();
    final auth = context.watch<AuthController>();
    final pricing = watchCartPricing(context);
    final width = math.min(430.0, MediaQuery.sizeOf(context).width);
    final mobile = Breakpoints.isMobile(context);

    return Drawer(
      width: width,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(),
      elevation: 0,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: mobile ? 22 : 30, vertical: mobile ? 30 : 37),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // .drawer-heading
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Kicker('Tu selección'),
                        const SizedBox(height: 18),
                        Text.rich(TextSpan(children: [
                          TextSpan(text: 'Carrito ', style: AppText.display(38, color: AppColors.wine)),
                          TextSpan(
                            text: '${cart.count} ${cart.count == 1 ? 'artículo' : 'artículos'}',
                            style: AppText.sans(size: 10, color: const Color(0xFFA88796)),
                          ),
                        ])),
                      ],
                    ),
                  ),
                  Clickable(
                    onTap: _close,
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(LucideIcons.x, size: 20, color: AppColors.wine),
                    ),
                  ),
                ],
              ),
              if (cart.count == 0)
                Expanded(child: _EmptyCart(onExplore: () {
                  _close();
                  context.go('/catalog');
                }))
              else ...[
                const SizedBox(height: 47),
                const HairLine(),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      for (final item in cart.items)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 52,
                                height: 52,
                                child: item.imageUrl != null
                                    ? MoveaImage(item.imageUrl)
                                    : Container(
                                        color: AppColors.cardRose,
                                        child: const Icon(LucideIcons.shoppingBag, size: 16, color: AppColors.rose),
                                      ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(item.title, style: AppText.serif(size: 16, color: AppColors.wine)),
                                    const SizedBox(height: 5),
                                    Text(
                                      item.isProduct
                                          ? 'Producto${item.variant != null && item.variant != Product.singleSize ? ' · Talla ${item.variant}' : ''} · x${item.quantity}'
                                          : (item.itemType == 'package' ? 'Paquete' : 'Curso'),
                                      style: AppText.sans(size: 10, color: const Color(0xFFA17F8F)),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(formatPrice(item.lineCents),
                                  style: AppText.sans(size: 11, color: AppColors.wine, weight: FontWeight.w500)),
                              const SizedBox(width: 10),
                              CircleIconButton(
                                icon: LucideIcons.x,
                                size: 26,
                                iconSize: 14,
                                background: AppColors.cardRose,
                                tooltip: 'Quitar',
                                onTap: () => cart.removeItem(item.itemType, item.itemId, item.variant),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                PromoDiscountRow(pricing),
                // .cart-total-row
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Row(
                    children: [
                      Text('Total', style: AppText.sans(size: 12, color: AppColors.mutedSoft)),
                      const Spacer(),
                      Text(formatPrice(pricing.totalCents), style: AppText.serif(size: 24, color: AppColors.wine)),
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
                const SizedBox(height: 24),
                _CheckoutButton(
                  label: _checkingOut
                      ? 'Procesando...'
                      : auth.isLoggedIn
                          ? (Api.backend.instantCheckout ? 'Pagar' : 'Solicitar acceso')
                          : 'Inicia sesión para continuar',
                  onTap: _checkingOut ? null : _handleCheckout,
                ),
                const SizedBox(height: 14),
                Center(
                  child: TextLink(
                    label: 'Ver carrito completo',
                    onTap: () {
                      _close();
                      context.go('/cart');
                    },
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(auth.isLoggedIn ? LucideIcons.checkCircle2 : LucideIcons.lock,
                        size: 13, color: AppColors.mutedSoft),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        auth.isLoggedIn
                            ? (Api.backend.instantCheckout
                                ? 'Pago simulado · no se cobra nada, acceso inmediato'
                                : 'La escuela coordina el pago y habilita tu acceso')
                            : 'Necesitas una cuenta para solicitar acceso',
                        style: AppText.sans(size: 10, color: AppColors.mutedSoft),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart({required this.onExplore});
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.shoppingBag, size: 30, color: AppColors.rose),
            const SizedBox(height: 16),
            Text(
              'Tu carrito está esperando\nalgo que te mueva.',
              textAlign: TextAlign.center,
              style: AppText.serif(size: 16, color: const Color(0xFF967886), height: 1.6),
            ),
            const SizedBox(height: 20),
            TextLink(label: 'Explorar clases', onTap: onExplore),
          ],
        ),
      );
}

/// `.checkout-button`
class _CheckoutButton extends StatelessWidget {
  const _CheckoutButton({required this.label, this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => HoverBuilder(
        onTap: onTap,
        builder: (context, hovered) => AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
          color: hovered && onTap != null ? AppColors.rose : AppColors.wine,
          child: Row(
            children: [
              Text(label, style: AppText.sans(size: 11, color: Colors.white)),
              const Spacer(),
              const Icon(LucideIcons.arrowRight, size: 17, color: Colors.white),
            ],
          ),
        ),
      );
}
