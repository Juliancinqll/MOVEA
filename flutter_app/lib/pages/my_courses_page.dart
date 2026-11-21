import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/api.dart';
import '../state/library_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/course_card.dart';
import '../widgets/states.dart';

/// Mis cursos: cursos comprados, progreso y "continuar la última clase vista".
class MyCoursesPage extends StatefulWidget {
  const MyCoursesPage({super.key});

  @override
  State<MyCoursesPage> createState() => _MyCoursesPageState();
}

class _OwnedCourse {
  final Course course;
  final List<Lesson> lessons;
  const _OwnedCourse(this.course, this.lessons);
}

class _MyCoursesPageState extends State<MyCoursesPage> {
  List<_OwnedCourse> _owned = [];
  bool _loading = true;
  String? _error;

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
    final library = context.read<LibraryController>();
    await library.refresh();
    final details = await Future.wait(library.enrolled.map(Api.fetchCourseDetail));
    if (!mounted) return;
    setState(() {
      _error = details.where((d) => d.hasError && d.data.$1 != null).map((d) => d.error).firstOrNull;
      _owned = [
        for (final d in details)
          if (d.data.$1 != null) _OwnedCourse(d.data.$1!, d.data.$2.expand((m) => m.lessons).toList()),
      ]..sort((a, b) => a.course.sortOrder.compareTo(b.course.sortOrder));
      _loading = false;
    });
  }

  void _open(Course c, Lesson? l) => context.go('/learn/${c.id}${l != null ? '/${l.id}' : ''}');

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryController>();
    final mobile = Breakpoints.isMobile(context);

    // Curso con la clase vista más recientemente → banner "Continúa".
    _OwnedCourse? resume;
    CourseProgress? resumeProgress;
    DateTime? resumeAt;
    for (final o in _owned) {
      final p = library.progressFor(o.lessons);
      final at = p.lastViewed == null ? null : library.progress[p.lastViewed!.id]?.updatedAt;
      if (at != null && (resumeAt == null || at.isAfter(resumeAt))) {
        resume = o;
        resumeProgress = p;
        resumeAt = at;
      }
    }

    return SectionWrap(
      padding: const EdgeInsets.only(top: 50, bottom: 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Kicker('Mi aprendizaje'),
          const SizedBox(height: 20),
          EmTitle(const [('Mis\n', false), ('cursos.', true)], size: clampVw(context, 41, 5, 66)),
          const SizedBox(height: 44),
          if (_loading)
            const Spinner(label: 'Cargando tus cursos...')
          else if (_error != null)
            ErrorState(message: _error!, onRetry: _load)
          else if (_owned.isEmpty)
            EmptyState(
              title: 'Aún no tienes cursos',
              message: 'Explora el catálogo y encuentra la clase que te mueva.',
              action: MoveaButton(
                label: 'Explorar el catálogo',
                icon: LucideIcons.arrowRight,
                onPressed: () => context.go('/catalog'),
              ),
            )
          else ...[
            if (resume != null && resumeProgress != null && resumeProgress.lastViewed != null) ...[
              _ResumeBanner(
                course: resume.course,
                lesson: resumeProgress.lastViewed!,
                progress: resumeProgress,
                mobile: mobile,
                onTap: () => _open(resume!.course, resumeProgress!.lastViewed),
              ),
              const SizedBox(height: 40),
            ],
            Text(
              '${_owned.length} ${_owned.length == 1 ? 'curso' : 'cursos'}',
              style: AppText.sans(size: 11, color: AppColors.mutedSoft),
            ),
            const SizedBox(height: 18),
            ResponsiveGrid(
              columns: mobile ? 1 : 3,
              rowGap: mobile ? 28 : 19,
              children: [
                for (var i = 0; i < _owned.length; i++)
                  Builder(builder: (context) {
                    final o = _owned[i];
                    final p = library.progressFor(o.lessons);
                    return CourseCard(
                      course: o.course,
                      index: i,
                      enrolled: true,
                      isMobile: mobile,
                      progress: p,
                      onContinue: () => _open(o.course, p.resumeLesson),
                    );
                  }),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ResumeBanner extends StatelessWidget {
  const _ResumeBanner({
    required this.course,
    required this.lesson,
    required this.progress,
    required this.mobile,
    required this.onTap,
  });

  final Course course;
  final Lesson lesson;
  final CourseProgress progress;
  final bool mobile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Kicker('Continúa donde lo dejaste', light: true),
        const SizedBox(height: 14),
        Text(lesson.title, style: AppText.display(mobile ? 28 : 34, color: Colors.white, height: 1.1)),
        const SizedBox(height: 6),
        Text(course.title, style: AppText.sans(size: 12, color: AppColors.pinkEm)),
        const SizedBox(height: 18),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: MoveaProgressBar(value: progress.fraction, color: AppColors.pinkEm, track: const Color(0x33FFFFFF)),
        ),
        const SizedBox(height: 8),
        Text(
          '${progress.percent}% completado · ${progress.pending} ${progress.pending == 1 ? 'clase pendiente' : 'clases pendientes'}',
          style: AppText.sans(size: 10, color: const Color(0xFFDCB8C7)),
        ),
      ],
    );
    final button = MoveaButton(
      label: 'Continuar clase',
      leadingIcon: Icons.play_arrow_rounded,
      variant: MoveaButtonVariant.light,
      onPressed: onTap,
    );

    return Container(
      decoration: const BoxDecoration(color: AppColors.wineJoin),
      clipBehavior: Clip.hardEdge,
      child: mobile
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(height: 160, child: MoveaImage(course.imageUrl)),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  info,
                  const SizedBox(height: 22),
                  button,
                ]),
              ),
            ])
          : Row(
              children: [
                SizedBox(width: 300, height: 230, child: MoveaImage(course.imageUrl)),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 28),
                    child: Row(children: [Expanded(child: info), const SizedBox(width: 24), button]),
                  ),
                ),
              ],
            ),
    );
  }
}
