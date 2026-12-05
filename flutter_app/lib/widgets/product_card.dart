import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import 'common.dart';
import 'course_card.dart';

/// Tarjeta de producto de la tienda con el mismo diseño que [CourseCard]:
/// foto con número y flecha, cuerpo de color y precio con botón.
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, this.index, this.isMobile = false});

  final Product product;
  final int? index;
  final bool isMobile;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final accent = accentForIndex(index);
    final isWine = accent == CardAccent.wine;
    final bg = switch (accent) {
      CardAccent.rose => AppColors.cardRose,
      CardAccent.cream => AppColors.cardCream,
      CardAccent.wine => AppColors.cardWine,
    };
    final fg = isWine ? Colors.white : const Color(0xFF621D38);
    void open() => context.go('/shop/${p.id}');

    return HoverBuilder(
      onTap: open,
      builder: (context, hovered) => AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, hovered ? -8 : 0, 0),
        decoration: BoxDecoration(
          color: bg,
          boxShadow: hovered ? const [BoxShadow(color: Color(0x442A061C), blurRadius: 30, offset: Offset(0, 18))] : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: isMobile ? 300 : 300,
              child: ClipRect(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedScale(
                      scale: hovered ? 1.05 : 1,
                      duration: const Duration(milliseconds: 500),
                      child: MoveaImage(p.cover, saturation: 1),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0.55, 1],
                          colors: [Color(0x00381222), Color(0x55381222)],
                        ),
                      ),
                    ),
                    if (index != null)
                      Positioned(
                        top: 18,
                        left: 18,
                        child: Text('0${index! + 1}', style: AppText.serif(size: 22, color: Colors.white)),
                      ),
                    if (p.soldOut)
                      Positioned(
                        top: 16,
                        right: 16,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(color: AppColors.wine, borderRadius: BorderRadius.circular(20)),
                          child: Text('AGOTADO', style: AppText.sans(size: 9, color: Colors.white, weight: FontWeight.w600)),
                        ),
                      ),
                    Positioned(
                      right: 15,
                      bottom: 15,
                      child: CircleIconButton(icon: LucideIcons.arrowRight, onTap: open, tooltip: 'Ver ${p.name}'),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(23, 22, 23, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Opacity(
                      opacity: 0.65,
                      child: Text(
                        (Product.categories[p.category] ?? '').toUpperCase(),
                        style: AppText.sans(size: 9, color: fg, letterSpacingEm: 0.16),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(p.name, style: AppText.serif(size: 27, color: fg, height: 1.15)),
                    if (p.sizes.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Opacity(
                        opacity: 0.7,
                        child: Text('Tallas ${p.sizes.join(' · ')}', style: AppText.sans(size: 11, color: fg)),
                      ),
                    ],
                    const Spacer(),
                    const SizedBox(height: 18),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        Text(formatPrice(p.priceCents), style: AppText.serif(size: 21, color: fg)),
                        AddButton(
                          label: p.soldOut ? 'Ver' : 'Ver producto',
                          icon: LucideIcons.arrowRight,
                          dark: isWine,
                          onTap: open,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cuadrícula de productos: 3 columnas en escritorio, 1 en móvil.
class ProductGrid extends StatelessWidget {
  const ProductGrid({super.key, required this.products});
  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    return ResponsiveGrid(
      columns: mobile ? 1 : 3,
      gap: 19,
      rowGap: mobile ? 28 : 19,
      children: [
        for (var i = 0; i < products.length; i++) ProductCard(product: products[i], index: i, isMobile: mobile),
      ],
    );
  }
}
