import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_theme.dart';
import 'common.dart';

/// Equivalente a src/components/States.tsx (`.state-container`)
class _StateContainer extends StatelessWidget {
  const _StateContainer({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 70, horizontal: 20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      );
}

class Spinner extends StatelessWidget {
  const Spinner({super.key, this.label});
  final String? label;

  @override
  Widget build(BuildContext context) => _StateContainer(children: [
        const SizedBox(
          width: 30,
          height: 30,
          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.rose),
        ),
        if (label != null) ...[
          const SizedBox(height: 16),
          Text(label!, style: AppText.sans(size: 12, color: AppColors.mutedSoft)),
        ],
      ]);
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => _StateContainer(children: [
        const Icon(LucideIcons.alertCircle, size: 36, color: AppColors.rose),
        const SizedBox(height: 14),
        Text(message, textAlign: TextAlign.center, style: AppText.sans(size: 13, color: AppColors.mutedAlt, height: 1.6)),
        if (onRetry != null) ...[
          const SizedBox(height: 20),
          MoveaButton(label: 'Reintentar', onPressed: onRetry),
        ],
      ]);
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, required this.message, this.action});
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => _StateContainer(children: [
        const Icon(LucideIcons.packageOpen, size: 42, color: AppColors.rose),
        const SizedBox(height: 16),
        Text(title, textAlign: TextAlign.center, style: AppText.serif(size: 24, color: AppColors.wine)),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center, style: AppText.sans(size: 13, color: AppColors.mutedAlt, height: 1.6)),
        if (action != null) ...[const SizedBox(height: 22), action!],
      ]);
}
