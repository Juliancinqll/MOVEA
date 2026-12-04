import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/api.dart';
import '../state/auth_controller.dart';
import '../state/cart_controller.dart';
import '../state/library_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/states.dart';
import '../widgets/video_view.dart';

/// Equivalente a src/pages/CourseDetailPage.tsx
class CourseDetailPage extends StatefulWidget {
  const CourseDetailPage({super.key, required this.courseId});
  final String courseId;

  @override
  State<CourseDetailPage> createState() => _CourseDetailPageState();
}

class _CourseDetailPageState extends State<CourseDetailPage> {
  Course? _course;
  List<CourseModule> _modules = [];
  List<CoursePackage> _packages = [];
  Set<String> _enrolledIds = {};
  bool _loading = true;
  String? _error;
  bool _playingSample = false;
  bool _added = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant CourseDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.courseId != widget.courseId) _load();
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
      _playingSample = false;
    });
    final detail = await Api.fetchCourseDetail(widget.courseId);
    if (!mounted) return;
    if (detail.hasError) {
      setState(() {
        _error = detail.error;
        _loading = false;
      });
      return;
    }
    final pkgs = await Api.fetchPackages();
    var enrolled = <String>{};
    if (mounted && context.read<AuthController>().isLoggedIn) {
      enrolled = (await Api.fetchEnrolledCourseIds()).data.toSet();
    }
    if (!mounted) return;
    setState(() {
      _course = detail.data.$1;
      _modules = detail.data.$2;
      _packages = pkgs.data;
      _enrolledIds = enrolled;
      _loading = false;
    });
  }

  void _handleAdd(CartController cart, Course course, bool isEnrolled) {
    if (cart.hasItem('course', course.id) || isEnrolled) return;
    cart.addItem(CartItem(
      itemType: 'course',
      itemId: course.id,
      title: course.title,
      priceCents: course.priceCents,
      imageUrl: course.imageUrl,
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
      return const SectionWrap(padding: EdgeInsets.symmetric(vertical: 80), child: Spinner(label: 'Cargando curso...'));
    }
    if (_error != null) {
      return SectionWrap(
        padding: const EdgeInsets.symmetric(vertical: 80),
        child: ErrorState(message: _error!, onRetry: _load),
      );
    }
    final course = _course;
    if (course == null) return const SizedBox.shrink();

    final cart = context.watch<CartController>();
    final mobile = Breakpoints.isMobile(context);
    final isEnrolled = _enrolledIds.contains(course.id) || context.watch<LibraryController>().owns(course.id);
    final inCart = cart.hasItem('course', course.id);
    final allLessons = _modules.expand((m) => m.lessons).toList();
    final totalSeconds = allLessons.fold<int>(0, (s, l) => s + l.durationSeconds);
    final freeLesson = allLessons.where((l) => l.isFreeSample).firstOrNull;
    final relatedPackages = _packages.where((p) => p.courses.any((c) => c.id == course.id)).toList();

    void goToLesson([Lesson? lesson]) {
      final target = lesson ?? allLessons.firstOrNull;
      context.go('/learn/${course.id}${target != null ? '/${target.id}' : ''}');
    }

    final purchaseCard = _PurchaseCard(
      course: course,
      totalLessons: allLessons.length,
      hasFreeLesson: freeLesson != null,
      isEnrolled: isEnrolled,
      inCart: inCart,
      added: _added,
      onAdd: () => _handleAdd(cart, course, isEnrolled),
      onStart: () => goToLesson(),
    );

    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Section(
          title: 'Sobre el curso',
          child: Text(course.description ?? '', style: AppText.sans(size: 14, color: AppColors.mutedAlt, height: 1.8)),
        ),
        if (course.instructor != null)
          _Section(title: 'Instructora', child: _InstructorBlock(instructor: course.instructor!)),
        if (freeLesson != null)
          _Section(
            title: 'Clase de muestra gratuita',
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: _playingSample && freeLesson.videoUrl != null
                  ? VideoView(url: freeLesson.videoUrl!)
                  : _SamplePlaceholder(imageUrl: course.imageUrl, onTap: () => setState(() => _playingSample = true)),
            ),
          ),
        _Section(
          title: 'Temario del curso',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < _modules.length; i++)
                _ModuleBlock(
                  index: i,
                  module: _modules[i],
                  isEnrolled: isEnrolled,
                  onLessonTap: isEnrolled ? goToLesson : null,
                ),
            ],
          ),
        ),
        if (relatedPackages.isNotEmpty)
          _Section(
            title: 'Disponible en paquetes',
            child: Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final pkg in relatedPackages)
                  SizedBox(width: mobile ? double.infinity : 300, child: _RelatedPackageCard(pkg: pkg)),
              ],
            ),
          ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DetailHero(course: course, totalLessons: allLessons.length, totalSeconds: totalSeconds),
        SectionWrap(
          padding: EdgeInsets.only(top: mobile ? 40 : 70, bottom: 100),
          child: mobile
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  purchaseCard,
                  const SizedBox(height: 40),
                  main,
                ])
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: main),
                    const SizedBox(width: 60),
                    SizedBox(width: 340, child: purchaseCard),
                  ],
                ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------

class _DetailHero extends StatelessWidget {
  const _DetailHero({required this.course, required this.totalLessons, required this.totalSeconds});
  final Course course;
  final int totalLessons;
  final int totalSeconds;

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    Widget meta(IconData icon, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: AppColors.pinkEm),
          const SizedBox(width: 7),
          Text(text, style: AppText.sans(size: 12, color: AppColors.pinkLight)),
        ]);

    return Stack(
      children: [
        Positioned.fill(child: MoveaImage(course.imageUrl, saturation: 0.7, placeholderColor: AppColors.wineDeep)),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x882F0B1E), Color(0xCC2F0B1E)],
              ),
            ),
          ),
        ),
        SectionWrap(
          padding: EdgeInsets.only(top: mobile ? 40 : 56, bottom: mobile ? 56 : 80),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HoverBuilder(
                onTap: () => context.go('/catalog'),
                builder: (context, hovered) => Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(LucideIcons.arrowLeft, size: 16, color: hovered ? Colors.white : AppColors.pinkEm),
                  const SizedBox(width: 8),
                  Text('Volver al catálogo',
                      style: AppText.sans(size: 11, color: hovered ? Colors.white : AppColors.pinkEm)),
                ]),
              ),
              SizedBox(height: mobile ? 40 : 60),
              Text(
                '${course.style} · ${course.level}'.toUpperCase(),
                style: AppText.kicker(color: AppColors.marqueeStar),
              ),
              const SizedBox(height: 16),
              Text(course.title, style: AppText.display(clampVw(context, 44, 6, 78), color: Colors.white, height: 1)),
              const SizedBox(height: 26),
              Wrap(
                spacing: 24,
                runSpacing: 12,
                children: [
                  if (course.durationText != null) meta(LucideIcons.calendar, course.durationText!),
                  meta(LucideIcons.play, '$totalLessons clases'),
                  meta(LucideIcons.clock3, formatTotalDuration(totalSeconds)),
                  if (course.instructor != null) meta(LucideIcons.users, course.instructor!.name),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 52),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: AppText.display(30, color: AppColors.wine)),
            const SizedBox(height: 18),
            child,
          ],
        ),
      );
}

class _InstructorBlock extends StatelessWidget {
  const _InstructorBlock({required this.instructor});
  final Instructor instructor;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (instructor.avatarUrl != null) ...[
            ClipOval(child: SizedBox(width: 76, height: 76, child: MoveaImage(instructor.avatarUrl, saturation: 0.75))),
            const SizedBox(width: 20),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(instructor.name, style: AppText.serif(size: 22, color: AppColors.wine)),
                if (instructor.bio != null) ...[
                  const SizedBox(height: 8),
                  Text(instructor.bio!, style: AppText.sans(size: 13, color: AppColors.mutedAlt, height: 1.7)),
                ],
              ],
            ),
          ),
        ],
      );
}

class _SamplePlaceholder extends StatelessWidget {
  const _SamplePlaceholder({required this.imageUrl, required this.onTap});
  final String? imageUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => HoverBuilder(
        onTap: onTap,
        builder: (context, hovered) => Stack(
          fit: StackFit.expand,
          children: [
            MoveaImage(imageUrl, saturation: 0.6),
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              color: hovered ? const Color(0x992F0B1E) : const Color(0x772F0B1E),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedScale(
                    scale: hovered ? 1.08 : 1,
                    duration: const Duration(milliseconds: 250),
                    child: Container(
                      width: 70,
                      height: 70,
                      decoration: const BoxDecoration(color: AppColors.surface, shape: BoxShape.circle),
                      child: const Icon(Icons.play_arrow_rounded, size: 36, color: AppColors.wine),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text('Ver muestra gratuita', style: AppText.serif(size: 18, color: Colors.white)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _ModuleBlock extends StatelessWidget {
  const _ModuleBlock({required this.index, required this.module, required this.isEnrolled, this.onLessonTap});
  final int index;
  final CourseModule module;
  final bool isEnrolled;
  final void Function(Lesson)? onLessonTap;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.border)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
              color: const Color(0xFFF8EEF1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('MÓDULO ${index + 1}', style: AppText.kicker()),
                  const SizedBox(height: 6),
                  Text(module.title, style: AppText.serif(size: 20, color: AppColors.wine)),
                  const SizedBox(height: 4),
                  Text(
                    '${module.lessons.length} clases · ${formatTotalDuration(module.totalSeconds)}',
                    style: AppText.sans(size: 10, color: AppColors.mutedSoft),
                  ),
                ],
              ),
            ),
            for (final lesson in module.lessons)
              _LessonRow(
                lesson: lesson,
                isEnrolled: isEnrolled,
                onTap: onLessonTap == null ? null : () => onLessonTap!(lesson),
              ),
          ],
        ),
      );
}

class _LessonRow extends StatelessWidget {
  const _LessonRow({required this.lesson, required this.isEnrolled, this.onTap});
  final Lesson lesson;
  final bool isEnrolled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final unlocked = lesson.isFreeSample || isEnrolled;
    return HoverBuilder(
      onTap: onTap,
      builder: (context, hovered) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: hovered && onTap != null ? const Color(0xFFFBF1F5) : Colors.transparent,
          border: const Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: lesson.isFreeSample ? AppColors.rose : (unlocked ? AppColors.cardRose : const Color(0xFFF3EDEF)),
              ),
              child: Icon(
                unlocked ? Icons.play_arrow_rounded : LucideIcons.lock,
                size: unlocked ? 16 : 13,
                color: lesson.isFreeSample ? Colors.white : (unlocked ? AppColors.wine : AppColors.mutedLight),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                lesson.title,
                style: AppText.sans(size: 13, color: unlocked ? AppColors.wine : AppColors.navLink),
              ),
            ),
            if (lesson.isFreeSample) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: AppColors.cardRose, borderRadius: BorderRadius.circular(20)),
                child: Text('GRATIS',
                    style: AppText.sans(size: 8, color: AppColors.rose, weight: FontWeight.w700, letterSpacingEm: 0.12)),
              ),
              const SizedBox(width: 12),
            ],
            Text(formatDuration(lesson.durationSeconds), style: AppText.sans(size: 11, color: AppColors.mutedSoft)),
          ],
        ),
      ),
    );
  }
}

class _RelatedPackageCard extends StatelessWidget {
  const _RelatedPackageCard({required this.pkg});
  final CoursePackage pkg;

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartController>();
    final owned = context.watch<LibraryController>().ownsPackage(pkg);
    final inCart = cart.hasItem('package', pkg.id) || owned;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.cardRose, border: Border.all(color: const Color(0xFFEBCAD7))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(LucideIcons.package, size: 18, color: AppColors.rose),
            const SizedBox(width: 10),
            Expanded(child: Text(pkg.title, style: AppText.serif(size: 20, color: AppColors.wine))),
          ]),
          const SizedBox(height: 6),
          Text('${pkg.courses.length} cursos incluidos', style: AppText.sans(size: 11, color: AppColors.mutedAlt)),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              Text(formatPrice(pkg.priceCents), style: AppText.serif(size: 22, color: AppColors.wine)),
              AddButton(
                label: owned ? 'Ya lo tienes' : inCart ? 'En carrito' : 'Añadir paquete',
                inCart: inCart,
                onTap: () => cart.addItem(CartItem(
                  itemType: 'package',
                  itemId: pkg.id,
                  title: pkg.title,
                  priceCents: pkg.priceCents,
                  imageUrl: pkg.imageUrl,
                )),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PurchaseCard extends StatelessWidget {
  const _PurchaseCard({
    required this.course,
    required this.totalLessons,
    required this.hasFreeLesson,
    required this.isEnrolled,
    required this.inCart,
    required this.added,
    required this.onAdd,
    required this.onStart,
  });

  final Course course;
  final int totalLessons;
  final bool hasFreeLesson;
  final bool isEnrolled;
  final bool inCart;
  final bool added;
  final VoidCallback onAdd;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    Widget banner(String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          margin: const EdgeInsets.only(bottom: 12),
          color: AppColors.successBg,
          child: Row(children: [
            const Icon(LucideIcons.checkCircle2, size: 18, color: AppColors.success),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: AppText.sans(size: 12, color: AppColors.success, weight: FontWeight.w500))),
          ]),
        );

    final includes = [
      '$totalLessons clases en video',
      Api.backend.instantCheckout ? 'Acceso permanente' : 'Acceso habilitado por la escuela',
      'Seguimiento de progreso',
      if (hasFreeLesson) 'Clase de muestra gratuita',
    ];

    return Container(
      padding: const EdgeInsets.all(28),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        boxShadow: [BoxShadow(color: AppColors.softShadow, blurRadius: 40, offset: Offset(0, 18))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(formatPrice(course.priceCents), style: AppText.display(42, color: AppColors.wine, height: 1.1)),
          const SizedBox(height: 4),
          Text(Api.backend.instantCheckout ? 'pago único · acceso permanente' : 'Inscripción y pago coordinados con la escuela', style: AppText.sans(size: 10, color: const Color(0xFFA98A97))),
          const SizedBox(height: 22),
          if (isEnrolled) ...[
            banner('Ya tienes este curso'),
            MoveaButton(label: 'Ir al curso', icon: LucideIcons.arrowRight, fullWidth: true, onPressed: onStart),
          ] else if (inCart)
            banner('En tu carrito')
          else
            MoveaButton(
              label: added ? 'Añadido' : 'Añadir al carrito',
              leadingIcon: added ? LucideIcons.checkCircle2 : LucideIcons.shoppingBag,
              fullWidth: true,
              onPressed: onAdd,
            ),
          const SizedBox(height: 22),
          const HairLine(),
          const SizedBox(height: 14),
          for (final item in includes)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                const Icon(LucideIcons.checkCircle2, size: 15, color: AppColors.rose),
                const SizedBox(width: 10),
                Expanded(child: Text(item, style: AppText.sans(size: 12, color: const Color(0xFF6E5260)))),
              ]),
            ),
        ],
      ),
    );
  }
}
