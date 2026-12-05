import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/api.dart';
import '../state/cart_controller.dart';
import '../state/ui_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/states.dart';

/// Tienda: ropa y accesorios de la escuela.
class ShopPage extends StatefulWidget {
  const ShopPage({super.key});

  @override
  State<ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends State<ShopPage> {
  List<Product> _products = [];
  bool _loading = true;
  String? _error;
  String? _category; // null = todo

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await Api.fetchProducts();
    if (!mounted) return;
    setState(() {
      _products = res.data.where((p) => p.isPublished).toList();
      _error = res.error;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final visible = _products.where((p) => _category == null || p.category == _category).toList();
    return SectionWrap(
      padding: const EdgeInsets.only(top: 50, bottom: 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Kicker('Ropa y accesorios'),
          const SizedBox(height: 20),
          EmTitle(const [('Ropa y\n', false), ('accesorios.', true)], size: clampVw(context, 41, 5, 66)),
          const SizedBox(height: 28),
          Wrap(spacing: 10, runSpacing: 10, children: [
            _Chip('Todo', _category == null, () => setState(() => _category = null)),
            for (final e in Product.categories.entries)
              _Chip(e.value, _category == e.key, () => setState(() => _category = e.key)),
          ]),
          const SizedBox(height: 30),
          if (_loading)
            const Spinner(label: 'Cargando tienda...')
          else if (_error != null)
            ErrorState(message: _error!, onRetry: _load)
          else if (visible.isEmpty)
            const EmptyState(title: 'Aún no hay productos', message: 'Pronto encontrarás aquí ropa y accesorios de Móvea.')
          else
            LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth < 560 ? 2 : (c.maxWidth < 900 ? 3 : 4);
              const gap = 18.0;
              final w = (c.maxWidth - gap * (cols - 1)) / cols;
              return Wrap(spacing: gap, runSpacing: 28, children: [
                for (final p in visible) SizedBox(width: w, child: _ProductCard(product: p)),
              ]);
            }),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.label, this.selected, this.onTap);
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Clickable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppColors.wine : Colors.transparent,
            border: Border.all(color: selected ? AppColors.wine : AppColors.border),
          ),
          child: Text(label.toUpperCase(),
              style: AppText.sans(size: 10, letterSpacingEm: 0.14, weight: FontWeight.w600, color: selected ? Colors.white : AppColors.wine)),
        ),
      );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product});
  final Product product;

  @override
  Widget build(BuildContext context) {
    final p = product;
    return HoverBuilder(
      onTap: () => context.go('/shop/${p.id}'),
      builder: (context, hovered) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 3 / 4,
            child: Stack(fit: StackFit.expand, children: [
              MoveaImage(p.cover, saturation: 1),
              if (p.soldOut)
                Positioned(
                  left: 10,
                  top: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    color: AppColors.wine,
                    child: Text('AGOTADO', style: AppText.sans(size: 9, color: Colors.white, weight: FontWeight.w600)),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          Text(Product.categories[p.category]!.toUpperCase(), style: AppText.sans(size: 9, color: AppColors.mutedSoft)),
          const SizedBox(height: 4),
          Text(p.name, style: AppText.serif(size: 17, color: hovered ? AppColors.rose : AppColors.wine)),
          const SizedBox(height: 4),
          Text(formatPrice(p.priceCents), style: AppText.sans(size: 13, color: AppColors.navLink, weight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// Ficha de un producto: fotos, talla, cantidad y botón de agregar al carrito.
class ProductDetailPage extends StatefulWidget {
  const ProductDetailPage({super.key, required this.productId});
  final String productId;

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  Product? _product;
  bool _loading = true;
  String? _error;
  String? _size;
  int _qty = 1;
  int _photo = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await Api.fetchProduct(widget.productId);
    if (!mounted) return;
    setState(() {
      _product = res.data;
      _error = res.error;
      _loading = false;
      final p = res.data;
      // Si solo hay una opción disponible, ya viene elegida.
      if (p != null && _size == null) {
        final open = p.variants.where((v) => p.stockOf(v) > 0).toList();
        if (open.length == 1) _size = open.first;
      }
    });
  }

  void _add(Product p) {
    final cart = context.read<CartController>();
    final ui = context.read<UiController>();
    final size = _size;
    if (size == null) {
      ui.showToast('Elige una talla.');
      return;
    }
    final inCart = cart.items.where((i) => i.isLine('product', p.id, size)).fold<int>(0, (s, i) => s + i.quantity);
    if (inCart + _qty > p.stockOf(size)) {
      ui.showToast('Solo quedan ${p.stockOf(size)} unidades de la talla $size.');
      return;
    }
    cart.addItem(CartItem(
      itemType: 'product',
      itemId: p.id,
      title: p.name,
      priceCents: p.priceCents,
      imageUrl: p.cover,
      variant: size,
      quantity: _qty,
    ));
    ui.showToast('Añadido al carrito.');
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Spinner(label: 'Cargando producto...');
    final p = _product;
    if (_error != null || p == null) {
      return SectionWrap(
        padding: const EdgeInsets.symmetric(vertical: 80),
        child: _error != null
            ? ErrorState(message: _error!, onRetry: _load)
            : EmptyState(
                title: 'Producto no disponible',
                message: 'Puede que ya no esté a la venta.',
                action: MoveaButton(label: 'Volver a la tienda', onPressed: () => context.go('/shop')),
              ),
      );
    }
    final mobile = Breakpoints.isMobile(context);
    final selectedStock = _size == null ? null : p.stockOf(_size!);
    final photos = p.images;
    final gallery = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AspectRatio(aspectRatio: 3 / 4, child: MoveaImage(photos.isEmpty ? null : photos[_photo.clamp(0, photos.length - 1)], saturation: 1)),
      if (photos.length > 1) ...[
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var i = 0; i < photos.length; i++)
            Clickable(
              onTap: () => setState(() => _photo = i),
              child: Container(
                width: 64,
                height: 80,
                decoration: BoxDecoration(border: Border.all(color: i == _photo ? AppColors.rose : AppColors.border, width: i == _photo ? 2 : 1)),
                child: MoveaImage(photos[i], saturation: 1),
              ),
            ),
        ]),
      ],
    ]);

    final info = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextLink(label: 'Volver a la tienda', icon: LucideIcons.arrowLeft, onTap: () => context.go('/shop')),
      const SizedBox(height: 22),
      Text(Product.categories[p.category]!.toUpperCase(), style: AppText.kicker(color: AppColors.rose)),
      const SizedBox(height: 10),
      Text(p.name, style: AppText.serif(size: clampVw(context, 32, 4, 46), color: AppColors.wine)),
      const SizedBox(height: 12),
      Text(formatPrice(p.priceCents), style: AppText.serif(size: 26, color: AppColors.wine)),
      if (p.description.isNotEmpty) ...[
        const SizedBox(height: 18),
        Text(p.description, style: AppText.sans(size: 14, color: AppColors.mutedAlt, height: 1.7)),
      ],
      const SizedBox(height: 26),
      if (p.soldOut)
        Text('Agotado por ahora.', style: AppText.sans(size: 14, color: AppColors.rose, weight: FontWeight.w600))
      else ...[
        if (p.sizes.isNotEmpty) ...[
          Text('TALLA', style: AppText.kicker(color: AppColors.wine)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final v in p.sizes)
              Opacity(
                opacity: p.stockOf(v) > 0 ? 1 : 0.35,
                child: Clickable(
                  onTap: p.stockOf(v) > 0
                      ? () => setState(() {
                            _size = v;
                            _qty = _qty.clamp(1, p.stockOf(v));
                          })
                      : null,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 46),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _size == v ? AppColors.wine : Colors.transparent,
                      border: Border.all(color: _size == v ? AppColors.wine : AppColors.border),
                    ),
                    child: Text(v, style: AppText.sans(size: 13, color: _size == v ? Colors.white : AppColors.wine, weight: FontWeight.w600)),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 20),
        ] else
          Builder(builder: (_) {
            _size ??= Product.singleSize;
            return const SizedBox.shrink();
          }),
        if (selectedStock != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(
              selectedStock <= 3 ? '¡Quedan solo $selectedStock!' : '$selectedStock disponibles',
              style: AppText.sans(size: 12, color: selectedStock <= 3 ? AppColors.rose : AppColors.mutedSoft),
            ),
          ),
        Text('CANTIDAD', style: AppText.kicker(color: AppColors.wine)),
        const SizedBox(height: 10),
        Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(onPressed: _qty > 1 ? () => setState(() => _qty--) : null, icon: const Icon(LucideIcons.minus, size: 16)),
          SizedBox(width: 34, child: Center(child: Text('$_qty', style: AppText.sans(size: 15, color: AppColors.wine, weight: FontWeight.w600)))),
          IconButton(
            onPressed: _qty < (selectedStock ?? CartController.maxQuantity).clamp(1, CartController.maxQuantity)
                ? () => setState(() => _qty++)
                : null,
            icon: const Icon(LucideIcons.plus, size: 16),
          ),
        ]),
        const SizedBox(height: 22),
        MoveaButton(label: 'Agregar al carrito', icon: LucideIcons.shoppingBag, variant: MoveaButtonVariant.dark, onPressed: () => _add(p)),
        const SizedBox(height: 12),
        TextLink(label: 'Ir al carrito', onTap: () => context.go('/cart')),
      ],
    ]);

    return SectionWrap(
      padding: const EdgeInsets.only(top: 40, bottom: 100),
      child: mobile
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [gallery, const SizedBox(height: 28), info])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: gallery)),
              const SizedBox(width: 56),
              Expanded(child: info),
            ]),
    );
  }
}
