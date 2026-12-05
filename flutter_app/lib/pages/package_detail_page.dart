import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/api.dart';
import '../state/cart_controller.dart';
import '../state/library_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/states.dart';

/// Contenido de un paquete: qué cursos incluye, con su precio por separado y el ahorro.
class PackageDetailPage extends StatefulWidget {
  const PackageDetailPage({super.key, required this.packageId});
  final String packageId;

  @override
  State<PackageDetailPage> createState() => _PackageDetailPageState();
}

class _PackageDetailPageState extends State<PackageDetailPage> {
  CoursePackage? _package;
  bool _loading = true;
  String? _error;
  bool _added = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant PackageDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.packageId != widget.packageId) _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await Api.fetchPackages();
    if (!mounted) return;
    setState(() {
      _error = result.error;
      _package = result.data.where((p) => p.id == widget.packageId).firstOrNull;
      _loading = false;
    });
  }

  void _add(CartController cart, CoursePackage pkg) {
    cart.addItem(CartItem(
      itemType: 'package',
      itemId: pkg.id,
      title: pkg.title,
      priceCents: pkg.priceCents,
      imageUrl: pkg.imageUrl,
    ));
    setState(() => _added = true);
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _added = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const SectionWrap(padding: EdgeInsets.symmetric(vertical: 80), child: Spinner(label: 'Cargando paquete...'));
    }
    final pkg = _package;
    if (_error != null || pkg == null) {
      return SectionWrap(
        padding: const EdgeInsets.symmetric(vertical: 80),
        child: _error != null
            ? ErrorState(message: _error!, onRetry: _load)
            : const EmptyState(title: 'Paquete no encontrado', message: 'Este paquete ya no está disponible.'),
      );
    }

    final mobile = Breakpoints.isMobile(context);
    final cart = context.watch<CartController>();
    final owned = context.watch<LibraryController>().ownsPackage(pkg);
    final inCart = cart.hasItem('package', pkg.id) || owned;
    final separate = pkg.courses.fold<int>(0, (s, c) => s + c.priceCents);
    final saving = separate - pkg.priceCents;

    final summary = Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('EL PAQUETE', style: AppText.kicker()),
          const SizedBox(height: 10),
          Text(formatPrice(pkg.priceCents), style: AppText.serif(size: 34, color: AppColors.wine)),
          if (saving > 0) ...[
            const SizedBox(height: 4),
            Text('Por separado ${formatPrice(separate)} · ahorras ${formatPrice(saving)}',
                style: AppText.sans(size: 11, color: AppColors.rose, weight: FontWeight.w600)),
          ],
          const SizedBox(height: 4),
          Text('${pkg.courses.length} cursos incluidos', style: AppText.sans(size: 11, color: AppColors.mutedAlt)),
          const SizedBox(height: 18),
          if (owned)
            MoveaButton(
              label: 'Ir a mis cursos',
              icon: LucideIcons.arrowRight,
              variant: MoveaButtonVariant.light,
              fullWidth: true,
              onPressed: () => context.go('/my-courses'),
            )
          else
            AddButton(
              label: inCart ? 'En carrito' : (_added ? 'Añadido' : 'Añadir el paquete'),
              icon: inCart || _added ? LucideIcons.checkCircle2 : LucideIcons.shoppingBag,
              inCart: inCart,
              onTap: inCart ? null : () => _add(cart, pkg),
            ),
        ],
      ),
    );

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Clickable(
          onTap: () => context.go('/catalog'),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(LucideIcons.arrowLeft, size: 14, color: AppColors.rose),
            const SizedBox(width: 6),
            Text('Volver al catálogo', style: AppText.sans(size: 11, color: AppColors.rose)),
          ]),
        ),
        const SizedBox(height: 22),
        const Kicker('Paquete'),
        const SizedBox(height: 12),
        Text(pkg.title, style: AppText.display(mobile ? 34 : 48, color: AppColors.wine, height: 1.05)),
        if (pkg.description != null) ...[
          const SizedBox(height: 14),
          Text(pkg.description!, style: AppText.sans(size: 14, color: AppColors.mutedAlt, height: 1.7)),
        ],
      ],
    );

    final courses = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Lo que incluye', style: AppText.display(mobile ? 26 : 32, color: AppColors.wine)),
        const SizedBox(height: 16),
        for (final c in pkg.courses) ...[
          _IncludedCourse(course: c, onTap: () => context.go('/course/${c.id}')),
          const SizedBox(height: 14),
        ],
      ],
    );

    return SectionWrap(
      padding: EdgeInsets.symmetric(vertical: mobile ? 36 : 64),
      child: mobile
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              header,
              const SizedBox(height: 24),
              summary,
              const SizedBox(height: 32),
              courses,
            ])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [header, const SizedBox(height: 40), courses]),
                ),
                const SizedBox(width: 40),
                Expanded(flex: 2, child: summary),
              ],
            ),
    );
  }
}

class _IncludedCourse extends StatelessWidget {
  const _IncludedCourse({required this.course, required this.onTap});
  final Course course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final details = [
      course.style,
      course.level,
      if (course.durationText != null) course.durationText!,
    ].join(' · ');
    return Clickable(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.border)),
        child: Row(
          children: [
            SizedBox(width: mobile ? 110 : 180, height: mobile ? 96 : 120, child: MoveaImage(course.imageUrl, saturation: 0.65)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(details.toUpperCase(),
                        style: AppText.sans(size: 8, color: AppColors.mutedSoft, letterSpacingEm: 0.14)),
                    const SizedBox(height: 6),
                    Text(course.title, style: AppText.serif(size: mobile ? 17 : 21, color: AppColors.wine)),
                    if (course.instructor != null) ...[
                      const SizedBox(height: 4),
                      Text(course.instructor!.name, style: AppText.sans(size: 11, color: AppColors.mutedAlt)),
                    ],
                    const SizedBox(height: 10),
                    Row(children: [
                      Text(formatPrice(course.priceCents),
                          style: AppText.sans(size: 11, color: AppColors.mutedSoft).copyWith(decoration: TextDecoration.lineThrough)),
                      const SizedBox(width: 14),
                      TextLink(label: 'Ver curso', onTap: onTap),
                    ]),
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
