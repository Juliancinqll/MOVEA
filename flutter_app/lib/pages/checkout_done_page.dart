import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/models.dart';
import '../services/api.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/cart_checkout.dart';
import '../widgets/common.dart';

/// Pantalla de "compra completada": qué se compró y un botón directo para ir al curso.
class CheckoutDonePage extends StatefulWidget {
  const CheckoutDonePage({super.key, required this.done});
  final CheckoutDone done;

  @override
  State<CheckoutDonePage> createState() => _CheckoutDonePageState();
}

class _CheckoutDonePageState extends State<CheckoutDonePage> {
  List<Course> _courses = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.done.courseIds.isEmpty) return;
    final res = await Api.fetchCourses();
    if (!mounted) return;
    setState(() => _courses = res.data.where((c) => widget.done.courseIds.contains(c.id)).toList());
  }

  @override
  Widget build(BuildContext context) {
    final done = widget.done;
    final mobile = Breakpoints.isMobile(context);
    final single = _courses.length == 1 ? _courses.first : null;
    final hasCourses = done.courseIds.isNotEmpty;

    return SectionWrap(
      padding: EdgeInsets.only(top: mobile ? 40 : 70, bottom: 100),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(color: AppColors.cardRose, shape: BoxShape.circle),
                child: const Icon(LucideIcons.check, size: 26, color: AppColors.wine),
              ),
              const SizedBox(height: 24),
              const Kicker('Compra completada'),
              const SizedBox(height: 16),
              EmTitle(
                hasCourses ? const [('¡Ya es\n', false), ('tuyo.', true)] : const [('¡Listo,\n', false), ('gracias.', true)],
                size: clampVw(context, 41, 5, 62),
              ),
              if (done.freeDiscount != null) ...[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  color: AppColors.cardRose,
                  child: Text(
                    'Tu primera clase fue gratis (−${formatPrice(done.freeDiscount!)}).',
                    style: AppText.sans(size: 13, color: AppColors.wine, weight: FontWeight.w500),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              Text(
                hasCourses
                    ? 'Ya puedes empezar. Tus cursos están en “Mis cursos” cuando quieras volver.'
                    : done.hadProducts
                        ? 'Tu pedido quedó registrado.'
                        : 'Ya tienes acceso a todo lo que elegiste.',
                style: AppText.sans(size: 14, color: AppColors.mutedAlt, height: 1.6),
              ),
              if (done.hadProducts) ...[
                const SizedBox(height: 10),
                Text(
                  'De tu pedido de la tienda: la escuela coordina contigo la entrega.',
                  style: AppText.sans(size: 13, color: AppColors.mutedAlt, height: 1.6),
                ),
              ],
              if (_courses.length > 1) ...[
                const SizedBox(height: 26),
                for (final c in _courses) _CourseRow(course: c),
              ],
              const SizedBox(height: 32),
              if (single != null)
                MoveaButton(
                  label: 'Ir a ${single.title}',
                  icon: LucideIcons.arrowRight,
                  variant: MoveaButtonVariant.dark,
                  fullWidth: true,
                  onPressed: () => context.go('/learn/${single.id}'),
                )
              else
                MoveaButton(
                  label: 'Ir a mis cursos',
                  icon: LucideIcons.arrowRight,
                  variant: MoveaButtonVariant.dark,
                  fullWidth: true,
                  onPressed: () => context.go('/my-courses'),
                ),
              const SizedBox(height: 22),
              Wrap(spacing: 28, runSpacing: 12, children: [
                if (single != null) TextLink(label: 'Ver mis cursos', icon: null, onTap: () => context.go('/my-courses')),
                TextLink(label: 'Seguir explorando', onTap: () => context.go('/catalog')),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _CourseRow extends StatelessWidget {
  const _CourseRow({required this.course});
  final Course course;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        color: AppColors.surface,
        child: Row(children: [
          SizedBox(width: 64, height: 64, child: MoveaImage(course.imageUrl)),
          const SizedBox(width: 14),
          Expanded(child: Text(course.title, style: AppText.serif(size: 18, color: AppColors.wine))),
          const SizedBox(width: 10),
          TextLink(label: 'Ir al curso', onTap: () => context.go('/learn/${course.id}')),
        ]),
      );
}
