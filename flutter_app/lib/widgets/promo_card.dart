import 'package:flutter/material.dart';

import '../models/promotions.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Tarjeta de promoción (inicio y vista previa del editor), con los colores y textos de [config].
/// Sigue la guía de marca: esquinas rectas como el resto del sitio, degradado suave en los
/// fondos oscuros y el arco con estrella ✦ de la identidad.
class PromoCard extends StatelessWidget {
  const PromoCard({super.key, required this.config, required this.firstMonthPrice, this.onTap});

  final PromoCardConfig config;

  /// Precio del primer mes ya formateado; sustituye a {precio} en el texto.
  final String firstMonthPrice;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = PromoCardConfig.color(config.background, AppColors.wine);
    final brand = PromoCardConfig.color(config.brand);
    final titleColor = PromoCardConfig.color(config.titleColor);
    final textColor = PromoCardConfig.color(config.textColor);
    final dark = bg.computeLuminance() < 0.25;
    // Fondo oscuro: del vino hacia un tono rosado, como el degradado del banner de la guía.
    final gradient = dark
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [bg, Color.lerp(bg, AppColors.pastel, 0.22)!],
          )
        : null;

    return Container(
      decoration: BoxDecoration(color: bg, gradient: gradient),
      clipBehavior: Clip.hardEdge,
      child: Stack(
        children: [
          Positioned(right: -70, top: -70, child: _Arc(color: brand)),
          Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('MOVEA', style: AppText.kicker(color: brand)),
                    const SizedBox(width: 8),
                    Text('✦', style: AppText.sans(size: 12, color: brand)),
                  ],
                ),
                const SizedBox(height: 28),
                Text(config.title, style: AppText.display(38, color: titleColor, height: 1.1)),
                const SizedBox(height: 22),
                Text(config.renderText(firstMonthPrice), style: AppText.sans(size: 15, color: textColor, height: 1.5)),
                const SizedBox(height: 22),
                TextLink(label: config.action, color: textColor, onTap: onTap),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Arco fino decorativo (el trazo circular del logo), en el color de marca de la tarjeta.
class _Arc extends StatelessWidget {
  const _Arc({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: 190,
        height: 190,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
      ),
    );
  }
}
