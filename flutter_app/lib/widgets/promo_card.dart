import 'package:flutter/material.dart';

import '../models/promotions.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Tarjeta de promoción (inicio y vista previa del editor), con los colores y textos de [config].
class PromoCard extends StatelessWidget {
  const PromoCard({super.key, required this.config, required this.firstMonthPrice, this.onTap});

  final PromoCardConfig config;

  /// Precio del primer mes ya formateado; sustituye a {precio} en el texto.
  final String firstMonthPrice;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final brand = PromoCardConfig.color(config.brand);
    final titleColor = PromoCardConfig.color(config.titleColor);
    final textColor = PromoCardConfig.color(config.textColor);
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: PromoCardConfig.color(config.background, AppColors.heading),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('MOVEA', style: AppText.sans(size: 13, color: brand)),
          const SizedBox(height: 28),
          Text(config.title, style: AppText.serif(size: 38, color: titleColor, height: 1.1)),
          const SizedBox(height: 22),
          Text(config.renderText(firstMonthPrice), style: AppText.sans(size: 15, color: textColor, height: 1.5)),
          const SizedBox(height: 22),
          TextLink(label: config.action, color: textColor, onTap: onTap),
        ],
      ),
    );
  }
}
