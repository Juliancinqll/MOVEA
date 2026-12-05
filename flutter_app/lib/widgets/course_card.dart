import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/cart_controller.dart';
import '../state/library_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import 'common.dart';

/// Acentos de tarjeta del diseño original (`.course-card.rose/.cream/.wine`).
enum CardAccent { rose, cream, wine }

CardAccent accentForIndex(int? index) =>
    index == null ? CardAccent.rose : CardAccent.values[index % CardAccent.values.length];

/// Equivalente a src/components/CourseCard.tsx
class CourseCard extends StatefulWidget {
  const CourseCard({
    super.key,
    required this.course,
    this.index,
    this.enrolled = false,
    this.isMobile = false,
    this.progress,
    this.onContinue,
  });

  final Course course;
  final int? index;

  /// Fuerza el estado "comprado" (además se consulta LibraryController).
  final bool enrolled;
  final bool isMobile;

  /// Si se indica, muestra barra de progreso y clases pendientes.
  final CourseProgress? progress;

  /// Abre la clase: "Continuar" o "Volver a ver" según su progreso.
  final VoidCallback? onContinue;

  @override
  State<CourseCard> createState() => _CourseCardState();
}

class _CourseCardState extends State<CourseCard> {
  bool _added = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _handleAdd(CartController cart, bool enrolled) {
    final c = widget.course;
    if (cart.hasItem('course', c.id) || enrolled) return;
    cart.addItem(CartItem(
      itemType: 'course',
      itemId: c.id,
      title: c.title,
      priceCents: c.priceCents,
      imageUrl: c.imageUrl,
    ));
    setState(() => _added = true);
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _added = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final course = widget.course;
    final cart = context.watch<CartController>();
    final library = context.watch<LibraryController>();
    final enrolled = widget.enrolled || library.owns(course.id);
    final inCart = cart.hasItem('course', course.id);
    final progress = widget.progress;
    final completed = library.progress[progress?.resumeLesson?.id]?.completed ?? false;
    final accent = accentForIndex(widget.index);
    final isWine = accent == CardAccent.wine;
    final bg = switch (accent) {
      CardAccent.rose => AppColors.cardRose,
      CardAccent.cream => AppColors.cardCream,
      CardAccent.wine => AppColors.cardWine,
    };
    final fg = isWine ? Colors.white : const Color(0xFF621D38);
    void goDetail() => context.go('/course/${course.id}');
    // En "Mis cursos" (onContinue) toda la tarjeta entra a las clases, igual que "Continuar".
    final openCard = widget.onContinue ?? goDetail;

    return HoverBuilder(
      onTap: openCard,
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
            // .course-image
            SizedBox(
              height: widget.isMobile ? 260 : 245,
              child: ClipRect(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedScale(
                      scale: hovered ? 1.05 : 1,
                      duration: const Duration(milliseconds: 500),
                      child: MoveaImage(course.imageUrl),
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
                    if (widget.index != null)
                      Positioned(
                        top: 18,
                        left: 18,
                        child: Text(
                          '0${widget.index! + 1}',
                          style: AppText.serif(size: 22, color: Colors.white),
                        ),
                      ),
                    if (enrolled)
                      Positioned(
                        top: 16,
                        right: 16,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(LucideIcons.checkCircle2, size: 13, color: AppColors.rose),
                            const SizedBox(width: 5),
                            Text('Acceso habilitado', style: AppText.sans(size: 10, color: AppColors.wine, weight: FontWeight.w600)),
                          ]),
                        ),
                      ),
                    Positioned(
                      right: 15,
                      bottom: 15,
                      child: CircleIconButton(icon: LucideIcons.arrowRight, onTap: openCard, tooltip: 'Ver ${course.title}'),
                    ),
                  ],
                ),
              ),
            ),
            // .course-info
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(23, 22, 23, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Opacity(
                      opacity: 0.65,
                      child: Text(
                        '${course.level} · ${course.style}'.toUpperCase(),
                        style: AppText.sans(size: 9, color: fg, letterSpacingEm: 0.16),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(course.title, style: AppText.serif(size: 27, color: fg, height: 1.15)),
                    const SizedBox(height: 7),
                    Opacity(
                      opacity: 0.7,
                      child: Text(course.instructor?.name ?? 'Movea', style: AppText.sans(size: 11, color: fg)),
                    ),
                    if (course.durationText != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(
                          border: Border.all(color: fg.withAlpha(0x40)),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(LucideIcons.clock3, size: 12, color: fg),
                          const SizedBox(width: 5),
                          Text(course.durationText!, style: AppText.sans(size: 10, color: fg)),
                        ]),
                      ),
                    ],
                    if (progress != null) ...[
                      const SizedBox(height: 16),
                      MoveaProgressBar(
                        value: progress.fraction,
                        color: isWine ? Colors.white : AppColors.rose,
                        track: fg.withAlpha(0x33),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        progress.pending == 0
                            ? '${progress.percent}% · ¡Curso completado!'
                            : '${progress.percent}% · ${progress.pending} ${progress.pending == 1 ? 'clase pendiente' : 'clases pendientes'}',
                        style: AppText.sans(size: 10, color: fg, weight: FontWeight.w500),
                      ),
                    ],
                    const Spacer(),
                    const SizedBox(height: 18),
                    // Wrap: si la tarjeta es estrecha, el botón baja a otra línea en vez de desbordar.
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        Text(formatPrice(course.priceCents), style: AppText.serif(size: 21, color: fg)),
                        if (enrolled)
                          _CourseLink(
                            label: widget.onContinue != null ? (completed ? 'Volver a ver' : 'Continuar') : 'Ver curso',
                            color: fg,
                            onTap: openCard,
                          )
                        else if (inCart)
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(LucideIcons.checkCircle2, size: 14, color: fg),
                            const SizedBox(width: 6),
                            Text('En el carrito', style: AppText.sans(size: 10, color: fg, weight: FontWeight.w500)),
                          ])
                        else
                          AddButton(
                            label: _added ? 'Añadido' : 'Añadir',
                            icon: _added ? LucideIcons.checkCircle2 : LucideIcons.shoppingBag,
                            dark: isWine,
                            onTap: () => _handleAdd(cart, enrolled),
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

/// `.course-link`
class _CourseLink extends StatelessWidget {
  const _CourseLink({required this.label, required this.color, this.onTap});
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Clickable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.only(bottom: 5),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: color))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: AppText.sans(size: 10, color: color)),
            const SizedBox(width: 8),
            Icon(LucideIcons.arrowRight, size: 14, color: color),
          ]),
        ),
      );
}

/// Grid de cursos: 3 columnas en escritorio, 1 en móvil (como `.course-grid`).
class CourseGrid extends StatelessWidget {
  const CourseGrid({super.key, required this.courses, this.enrolledIds = const {}, this.numbered = true});
  final List<Course> courses;
  final Set<String> enrolledIds;
  final bool numbered;

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    return ResponsiveGrid(
      columns: mobile ? 1 : 3,
      gap: 19,
      rowGap: mobile ? 28 : 19,
      children: [
        for (var i = 0; i < courses.length; i++)
          CourseCard(
            course: courses[i],
            index: numbered ? i : null,
            enrolled: enrolledIds.contains(courses[i].id),
            isMobile: mobile,
          ),
      ],
    );
  }
}
