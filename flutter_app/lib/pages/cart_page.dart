import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../models/promotions.dart';
import '../services/api.dart';
import '../state/auth_controller.dart';
import '../state/cart_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/cart_checkout.dart';
import '../widgets/cart_promo.dart';
import '../widgets/common.dart';
import '../widgets/states.dart';

/// Página completa del carrito (/cart). Misma lógica que el panel lateral.
class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  bool _checkingOut = false;
  String? _error;
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _notes = TextEditingController();

  @override
  void initState() {
    super.initState();
    _name.text = context.read<AuthController>().profile?.displayName ?? '';
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _address, _city, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  ShippingInfo get _shipping =>
      ShippingInfo(name: _name.text, phone: _phone.text, address: _address.text, city: _city.text, notes: _notes.text);

  Future<void> _checkout() async {
    final needsShipping = context.read<CartController>().hasProducts && context.read<AuthController>().isLoggedIn;
    final invalid = needsShipping ? _shipping.validate() : null;
    if (invalid != null) {
      setState(() => _error = invalid);
      return;
    }
    setState(() {
      _checkingOut = true;
      _error = null;
    });
    final error = await submitCart(context, shipping: needsShipping ? _shipping : null);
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
    final mobile = Breakpoints.isMobile(context);

    final items = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const HairLine(),
        for (final item in cart.items) _CartRow(item: item, mobile: mobile),
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerLeft,
          child: TextLink(label: 'Vaciar carrito', icon: null, color: AppColors.rose, onTap: cart.clear),
        ),
        if (cart.hasProducts) ...[
          const SizedBox(height: 34),
          _ShippingForm(name: _name, phone: _phone, address: _address, city: _city, notes: _notes),
        ],
      ],
    );

    final summary = _Summary(
      count: cart.count,
      pricing: watchCartPricing(context),
      loggedIn: auth.isLoggedIn,
      checkingOut: _checkingOut,
      error: _error,
      onCheckout: _checkout,
    );

    return SectionWrap(
      padding: const EdgeInsets.only(top: 50, bottom: 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Kicker('Tu selección'),
          const SizedBox(height: 20),
          EmTitle(const [('Tu\n', false), ('carrito.', true)], size: clampVw(context, 41, 5, 66)),
          const SizedBox(height: 44),
          if (cart.count == 0)
            EmptyState(
              title: 'Tu carrito está vacío',
              message: 'Explora el catálogo y agrega la clase que te mueva.',
              action: MoveaButton(
                label: 'Explorar el catálogo',
                icon: LucideIcons.arrowRight,
                onPressed: () => context.go('/catalog'),
              ),
            )
          else if (mobile)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [items, const SizedBox(height: 32), summary],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: items),
                const SizedBox(width: 48),
                Expanded(flex: 2, child: summary),
              ],
            ),
        ],
      ),
    );
  }
}

class _CartRow extends StatelessWidget {
  const _CartRow({required this.item, required this.mobile});
  final CartItem item;
  final bool mobile;

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartController>();
    final size = mobile ? 64.0 : 84.0;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
      child: Row(
        children: [
          SizedBox(
            width: size,
            height: size,
            child: item.imageUrl != null
                ? MoveaImage(item.imageUrl)
                : Container(
                    color: AppColors.cardRose,
                    child: const Icon(LucideIcons.shoppingBag, size: 18, color: AppColors.rose),
                  ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, style: AppText.serif(size: mobile ? 16 : 20, color: AppColors.wine)),
                const SizedBox(height: 6),
                Text(
                  item.isProduct
                      ? 'Producto${item.variant != null && item.variant != Product.singleSize ? ' · Talla ${item.variant}' : ''}'
                      : (item.itemType == 'package' ? 'Paquete' : 'Curso'),
                  style: AppText.sans(size: 10, color: const Color(0xFFA17F8F)),
                ),
                if (item.isProduct) ...[
                  const SizedBox(height: 8),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    InkWell(
                      onTap: () => cart.setQuantity(item.itemType, item.itemId, item.variant, item.quantity - 1),
                      child: const Padding(padding: EdgeInsets.all(4), child: Icon(LucideIcons.minus, size: 14, color: AppColors.wine)),
                    ),
                    SizedBox(
                      width: 28,
                      child: Center(child: Text('${item.quantity}', style: AppText.sans(size: 13, color: AppColors.wine, weight: FontWeight.w600))),
                    ),
                    InkWell(
                      onTap: () => cart.setQuantity(item.itemType, item.itemId, item.variant, item.quantity + 1),
                      child: const Padding(padding: EdgeInsets.all(4), child: Icon(LucideIcons.plus, size: 14, color: AppColors.wine)),
                    ),
                  ]),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(formatPrice(item.lineCents),
              style: AppText.sans(size: 12, color: AppColors.wine, weight: FontWeight.w500)),
          const SizedBox(width: 12),
          CircleIconButton(
            icon: LucideIcons.x,
            size: 28,
            iconSize: 14,
            background: AppColors.cardRose,
            tooltip: 'Quitar',
            onTap: () => cart.removeItem(item.itemType, item.itemId, item.variant),
          ),
        ],
      ),
    );
  }
}

class _ShippingForm extends StatelessWidget {
  const _ShippingForm({required this.name, required this.phone, required this.address, required this.city, required this.notes});
  final TextEditingController name, phone, address, city, notes;

  @override
  Widget build(BuildContext context) {
    Widget field(String label, TextEditingController c, {int lines = 1, TextInputType? type}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label.toUpperCase(), style: AppText.kicker(color: AppColors.wine)),
            const SizedBox(height: 6),
            TextField(
              controller: c,
              maxLines: lines,
              keyboardType: type,
              style: AppText.sans(size: 13, color: AppColors.wine),
              decoration: const InputDecoration(
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: AppColors.border)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: AppColors.border)),
              ),
            ),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Datos de envío', style: AppText.serif(size: 22, color: AppColors.wine)),
      const SizedBox(height: 6),
      Text('Para entregarte los productos de la tienda.', style: AppText.sans(size: 12, color: AppColors.mutedSoft)),
      const SizedBox(height: 16),
      field('Nombre de quien recibe', name),
      field('Teléfono', phone, type: TextInputType.phone),
      field('Dirección', address),
      field('Ciudad', city),
      field('Notas (opcional)', notes, lines: 2),
    ]);
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.count,
    required this.pricing,
    required this.loggedIn,
    required this.checkingOut,
    required this.error,
    required this.onCheckout,
  });

  final int count;
  final CartPricing pricing;
  final bool loggedIn;
  final bool checkingOut;
  final String? error;
  final VoidCallback onCheckout;

  @override
  Widget build(BuildContext context) {
    final instant = Api.backend.instantCheckout;
    return Container(
      padding: const EdgeInsets.all(28),
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Kicker('Resumen'),
          const SizedBox(height: 20),
          Row(
            children: [
              Text('$count ${count == 1 ? 'artículo' : 'artículos'}',
                  style: AppText.sans(size: 12, color: AppColors.mutedSoft)),
              const Spacer(),
            ],
          ),
          PromoDiscountRow(pricing),
          const PromoGuestNote(),
          const SizedBox(height: 14),
          Row(
            children: [
              Text('Total', style: AppText.sans(size: 12, color: AppColors.mutedSoft)),
              const Spacer(),
              Text(formatPrice(pricing.totalCents), style: AppText.serif(size: 28, color: AppColors.wine)),
            ],
          ),
          if (error != null)
            Container(
              margin: const EdgeInsets.only(top: 16),
              padding: const EdgeInsets.all(12),
              color: AppColors.errorBg,
              child: Text(error!, style: AppText.sans(size: 11, color: AppColors.rose)),
            ),
          const SizedBox(height: 24),
          MoveaButton(
            label: loggedIn ? (instant ? 'Pagar' : 'Solicitar acceso') : 'Inicia sesión para continuar',
            icon: LucideIcons.arrowRight,
            variant: MoveaButtonVariant.dark,
            fullWidth: true,
            loading: checkingOut,
            onPressed: onCheckout,
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(loggedIn ? LucideIcons.checkCircle2 : LucideIcons.lock, size: 13, color: AppColors.mutedSoft),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  loggedIn
                      ? (instant
                          ? 'Pago simulado · no se cobra nada, acceso inmediato'
                          : 'La escuela coordina el pago y habilita tu acceso')
                      : 'Necesitas una cuenta para solicitar acceso',
                  style: AppText.sans(size: 10, color: AppColors.mutedSoft),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Center(child: TextLink(label: 'Seguir explorando', onTap: () => context.go('/catalog'))),
        ],
      ),
    );
  }
}
