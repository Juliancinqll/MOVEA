import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/api.dart';
import '../state/library_controller.dart';
import '../state/auth_controller.dart';
import '../state/ui_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../utils/video_url.dart';
import '../widgets/common.dart';
import '../widgets/states.dart';
import '../widgets/video_view.dart';

/// Reproductor de clases: video, módulos y lecciones, anterior/siguiente,
/// marcar como completada y progreso del curso.
/// Al abrir una clase se registra como "vista" (alimenta "Continuar").
class LearnPage extends StatefulWidget {
  const LearnPage({super.key, required this.courseId, this.lessonId});
  final String courseId;
  final String? lessonId;

  @override
  State<LearnPage> createState() => _LearnPageState();
}

class _LearnPageState extends State<LearnPage> {
  Course? _course;
  List<CourseModule> _modules = [];
  bool _enrolled = false;
  String? _touchedLessonId;
  bool _loading = true;
  String? _error;
  int _lastSavedSecond = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant LearnPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.courseId != widget.courseId) _load();
    if (oldWidget.lessonId != widget.lessonId) _lastSavedSecond = 0;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final library = context.read<LibraryController>();
    final (detail, _) = await (Api.fetchCourseDetail(widget.courseId), library.refresh()).wait;
    if (!mounted) return;
    setState(() {
      _error = detail.error ?? library.error;
      _course = detail.data.$1;
      _modules = detail.data.$2;
      _enrolled = library.owns(widget.courseId);
      _loading = false;
    });
  }

  List<Lesson> get _lessons => _modules.expand((m) => m.lessons).toList();

  bool _canWatch(Lesson l) => _enrolled || l.isFreeSample || context.read<AuthController>().isAdmin;

  LibraryController get _library => context.read<LibraryController>();

  Future<void> _setCompleted(Lesson lesson, bool completed) async {
    final pos = _library.progress[lesson.id]?.positionSeconds ?? 0;
    final error = await _library.saveProgress(lesson.id, completed: completed, positionSeconds: pos);
    if (mounted && error != null) context.read<UiController>().showToast(error);
  }

  void _onPosition(Lesson lesson, Duration position) {
    final sec = position.inSeconds;
    // Guarda la posición cada 10 s para poder retomar.
    if ((sec - _lastSavedSecond).abs() >= 10) {
      _lastSavedSecond = sec;
      final completed = _library.progress[lesson.id]?.completed ?? false;
      _library.saveProgress(lesson.id, completed: completed, positionSeconds: sec);
    }
  }

  /// Marca la clase como "vista ahora" sin cambiar su estado ni su posición.
  void _touch(Lesson lesson) {
    if (_touchedLessonId == lesson.id) return;
    _touchedLessonId = lesson.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final p = _library.progress[lesson.id];
      _library.saveProgress(lesson.id, completed: p?.completed ?? false, positionSeconds: p?.positionSeconds ?? 0);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const SectionWrap(padding: EdgeInsets.symmetric(vertical: 80), child: Spinner(label: 'Preparando tu clase...'));
    }
    if (_error != null || _course == null) {
      return SectionWrap(
        padding: const EdgeInsets.symmetric(vertical: 80),
        child: ErrorState(message: _error ?? 'Curso no encontrado', onRetry: _load),
      );
    }

    final course = _course!;
    final lessons = _lessons;
    if (lessons.isEmpty) {
      return const SectionWrap(
        padding: EdgeInsets.symmetric(vertical: 80),
        child: EmptyState(title: 'Sin clases todavía', message: 'Este curso aún no tiene lecciones publicadas.'),
      );
    }

    final current = lessons.where((l) => l.id == widget.lessonId).firstOrNull ?? lessons.first;
    final index = lessons.indexOf(current);
    final next = index + 1 < lessons.length ? lessons[index + 1] : null;
    final prev = index > 0 ? lessons[index - 1] : null;
    final canWatch = _canWatch(current);
    final library = context.watch<LibraryController>();
    final progress = library.progress;
    final summary = library.progressFor(lessons);
    final mobile = Breakpoints.isMobile(context);
    final isDone = progress[current.id]?.completed ?? false;
    if (canWatch && _enrolled) _touch(current);

    void open(Lesson l) => context.go('/learn/${course.id}/${l.id}');

    final player = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (library.error != null) Text(library.error!, style: AppText.sans(size: 12, color: AppColors.rose)),
        AspectRatio(
          aspectRatio: 16 / 9,
          child: canWatch && current.videoUrl != null
              ? VideoView(
                  key: ValueKey(current.id),
                  url: current.videoUrl!,
                  startAt: isDone ? Duration.zero : Duration(seconds: progress[current.id]?.positionSeconds ?? 0),
                  onPosition: (p) => _onPosition(current, p),
                  expectedDuration: Duration(seconds: current.durationSeconds),
                  onEnded: () => _setCompleted(current, true),
                )
              : _LockedPlayer(courseId: course.id),
        ),
        if (mobile && canWatch && driveFileId(current.videoUrl ?? '') != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              'Toca el video para mostrar u ocultar los controles.',
              style: AppText.sans(size: 11, color: AppColors.muted),
            ),
          ),
        const SizedBox(height: 26),
        Text('CLASE ${index + 1} DE ${lessons.length}', style: AppText.kicker()),
        const SizedBox(height: 10),
        Text(current.title, style: AppText.display(mobile ? 30 : 38, color: AppColors.wine, height: 1.1)),
        const SizedBox(height: 22),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (canWatch && _enrolled)
              MoveaButton(
                label: isDone ? 'Completada' : 'Marcar como completada',
                leadingIcon: isDone ? LucideIcons.checkCircle2 : LucideIcons.check,
                variant: isDone ? MoveaButtonVariant.light : MoveaButtonVariant.wine,
                // Una vez completada la clase ya no se puede desmarcar.
                onPressed: isDone ? null : () => _setCompleted(current, true),
              ),
            if (prev != null) TextLink(label: 'Anterior', icon: LucideIcons.arrowLeft, onTap: () => open(prev)),
            if (next != null && isDone && _enrolled)
              MoveaButton(label: 'Siguiente clase', icon: LucideIcons.arrowRight, onPressed: () => open(next))
            else if (next != null)
              TextLink(label: 'Siguiente clase', onTap: () => open(next)),
          ],
        ),
      ],
    );

    final sidebar = Container(
      decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Clickable(
                  onTap: () => context.go('/course/${course.id}'),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(LucideIcons.arrowLeft, size: 14, color: AppColors.rose),
                    const SizedBox(width: 6),
                    Text('Ver ficha del curso', style: AppText.sans(size: 11, color: AppColors.rose)),
                  ]),
                ),
                const SizedBox(height: 14),
                Text(course.title, style: AppText.serif(size: 22, color: AppColors.wine)),
                if (_enrolled) ...[
                  const SizedBox(height: 14),
                  MoveaProgressBar(value: summary.fraction),
                  const SizedBox(height: 8),
                  Text(
                    '${summary.percent}% completado · ${summary.completed} de ${summary.total} clases',
                    style: AppText.sans(size: 10, color: AppColors.mutedSoft),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    summary.pending == 0
                        ? '¡Curso completado!'
                        : '${summary.pending} ${summary.pending == 1 ? 'clase pendiente' : 'clases pendientes'}',
                    style: AppText.sans(size: 10, color: AppColors.rose, weight: FontWeight.w600),
                  ),
                ],
              ],
            ),
          ),
          for (var mi = 0; mi < _modules.length; mi++) ...[
            Container(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              color: const Color(0xFFF8EEF1),
              child: Text('MÓDULO ${mi + 1} · ${_modules[mi].title}'.toUpperCase(),
                  style: AppText.sans(size: 9, color: AppColors.rose, weight: FontWeight.w600, letterSpacingEm: 0.12)),
            ),
            for (final l in _modules[mi].lessons)
              _SidebarLesson(
                lesson: l,
                active: l.id == current.id,
                completed: progress[l.id]?.completed ?? false,
                locked: !_canWatch(l),
                onTap: () => open(l),
              ),
          ],
        ],
      ),
    );

    return SectionWrap(
      padding: EdgeInsets.only(top: mobile ? 30 : 50, bottom: 90),
      child: mobile
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [player, const SizedBox(height: 36), sidebar])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: player),
                const SizedBox(width: 40),
                SizedBox(width: 340, child: sidebar),
              ],
            ),
    );
  }
}

class _LockedPlayer extends StatelessWidget {
  const _LockedPlayer({required this.courseId});
  final String courseId;

  @override
  Widget build(BuildContext context) => Container(
        color: const Color(0xFF2F0B1E),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.lock, size: 30, color: AppColors.pinkEm),
            const SizedBox(height: 14),
            Text('Esta clase es parte del curso completo',
                textAlign: TextAlign.center, style: AppText.serif(size: 20, color: Colors.white)),
            const SizedBox(height: 18),
            MoveaButton(
              label: 'Ver curso',
              icon: LucideIcons.arrowRight,
              variant: MoveaButtonVariant.light,
              onPressed: () => context.go('/course/$courseId'),
            ),
          ],
        ),
      );
}

class _SidebarLesson extends StatelessWidget {
  const _SidebarLesson({
    required this.lesson,
    required this.active,
    required this.completed,
    required this.locked,
    required this.onTap,
  });

  final Lesson lesson;
  final bool active;
  final bool completed;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => HoverBuilder(
        onTap: onTap,
        builder: (context, hovered) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: active ? AppColors.cardRose : (hovered ? const Color(0xFFFBF1F5) : Colors.transparent),
            border: Border(
              top: const BorderSide(color: AppColors.border),
              left: BorderSide(color: active ? AppColors.rose : Colors.transparent, width: 3),
            ),
          ),
          child: Row(
            children: [
              Icon(
                completed
                    ? LucideIcons.checkCircle2
                    : locked
                        ? LucideIcons.lock
                        : LucideIcons.playCircle,
                size: 16,
                color: completed ? AppColors.success : (locked ? AppColors.mutedLight : AppColors.rose),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  lesson.title,
                  style: AppText.sans(
                    size: 12,
                    color: locked ? AppColors.mutedSoft : AppColors.wine,
                    weight: active ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(formatDuration(lesson.durationSeconds), style: AppText.sans(size: 10, color: AppColors.mutedSoft)),
            ],
          ),
        ),
      );
}
