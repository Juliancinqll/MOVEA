import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../utils/video_url.dart';
import '../services/api.dart';
import '../state/ui_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/admin_forms.dart';
import '../widgets/common.dart';
import '../widgets/drive_upload_button.dart';
import '../widgets/states.dart';

/// Crear / editar un curso y gestionar su temario (módulos → clases).
/// Ruta: `/admin/course/new` o `/admin/course/:id`.
class AdminCoursePage extends StatefulWidget {
  const AdminCoursePage({super.key, required this.courseId});
  final String courseId;

  bool get isNew => courseId == 'new';

  @override
  State<AdminCoursePage> createState() => _AdminCoursePageState();
}

class _AdminCoursePageState extends State<AdminCoursePage> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _style = TextEditingController();
  final _level = TextEditingController();
  final _price = TextEditingController();
  final _image = TextEditingController();
  final _sampleVideo = TextEditingController();
  final _duration = TextEditingController();
  String? _instructorId;
  bool _featured = false;
  bool _published = false;
  int _sortOrder = 0;

  List<Instructor> _instructors = [];
  List<CourseModule> _modules = [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminCoursePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.courseId != widget.courseId) _load();
  }

  @override
  void dispose() {
    for (final c in [_title, _description, _style, _level, _price, _image, _sampleVideo, _duration]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load({bool keepForm = false}) async {
    setState(() {
      _loading = !keepForm;
      _error = null;
    });
    final instructors = await Api.fetchInstructors();
    if (widget.isNew) {
      if (!mounted) return;
      setState(() {
        _instructors = instructors.data;
        _loading = false;
      });
      return;
    }
    final detail = await Api.fetchCourseDetail(widget.courseId);
    if (!mounted) return;
    final c = detail.data.$1;
    setState(() {
      _instructors = instructors.data;
      _modules = detail.data.$2;
      _error = detail.error;
      _loading = false;
      if (c != null && !keepForm) {
        _title.text = c.title;
        _description.text = c.description ?? '';
        _style.text = c.style;
        _level.text = c.level;
        _price.text = centsToInput(c.priceCents);
        _image.text = c.imageUrl ?? '';
        _sampleVideo.text = c.sampleVideoUrl ?? '';
        _duration.text = c.durationText ?? '';
        _instructorId = _instructors.any((i) => i.id == c.instructorId) ? c.instructorId : null;
        _featured = c.isFeatured;
        _published = c.isPublished;
        _sortOrder = c.sortOrder;
      }
    });
  }

  void _toast(String m) => context.read<UiController>().showToast(m);
  String? _orNull(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _saveCourse() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final res = await Api.saveCourse(Course(
      id: widget.isNew ? '' : widget.courseId,
      title: _title.text.trim(),
      description: _orNull(_description),
      style: _style.text.trim(),
      level: _level.text.trim(),
      priceCents: parsePriceToCents(_price.text)!,
      imageUrl: _orNull(_image),
      sampleVideoUrl: _orNull(_sampleVideo),
      instructorId: _instructorId,
      durationText: _orNull(_duration),
      isFeatured: _featured,
      isPublished: _published,
      sortOrder: _sortOrder,
    ));
    if (!mounted) return;
    setState(() => _saving = false);
    if (res.hasError) return _toast(res.error!);
    _toast(widget.isNew ? 'Curso creado. Ahora añade módulos y clases.' : 'Curso guardado');
    if (widget.isNew) context.go('/admin/course/${res.data}');
  }

  Future<void> _editModule([CourseModule? m]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ModuleDialog(courseId: widget.courseId, module: m),
    );
    if (saved == true) {
      _toast(m == null ? 'Módulo creado' : 'Módulo actualizado');
      await _load(keepForm: true);
    }
  }

  Future<void> _deleteModule(CourseModule m) async {
    final ok = await confirmDelete(
      context,
      title: '¿Eliminar "${m.title}"?',
      message: 'Se borrarán también sus ${m.lessons.length} clases.',
    );
    if (!ok) return;
    final err = await Api.deleteModule(m.id);
    _toast(err ?? 'Módulo eliminado');
    if (err == null) await _load(keepForm: true);
  }

  Future<void> _editLesson(CourseModule m, [Lesson? l]) async {
    final saved = await showDialog<bool>(context: context, builder: (_) => _LessonDialog(moduleId: m.id, lesson: l));
    if (saved == true) {
      _toast(l == null ? 'Clase creada' : 'Clase actualizada');
      await _load(keepForm: true);
    }
  }

  Future<void> _deleteLesson(Lesson l) async {
    final ok = await confirmDelete(context, title: '¿Eliminar "${l.title}"?', message: 'Esta acción no se puede deshacer.');
    if (!ok) return;
    final err = await Api.deleteLesson(l.id);
    _toast(err ?? 'Clase eliminada');
    if (err == null) await _load(keepForm: true);
  }

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    if (_loading) {
      return const SectionWrap(padding: EdgeInsets.symmetric(vertical: 80), child: Spinner(label: 'Cargando curso...'));
    }
    if (_error != null) {
      return SectionWrap(
        padding: const EdgeInsets.symmetric(vertical: 80),
        child: ErrorState(message: _error!, onRetry: _load),
      );
    }

    Widget half(Widget a, Widget b) => mobile
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, b])
        : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: a),
            const SizedBox(width: 16),
            Expanded(child: b),
          ]);

    final form = Container(
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.border)),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Datos del curso', style: AppText.serif(size: 22, color: AppColors.wine)),
            const SizedBox(height: 18),
            AdminField(label: 'Título', controller: _title, required: true),
            AdminField(label: 'Descripción', controller: _description, maxLines: 4),
            half(
              AdminField(label: 'Estilo', controller: _style, required: true, hint: 'Ballet, Bachata...'),
              AdminField(label: 'Nivel', controller: _level, required: true, hint: 'Para empezar, Intermedio...'),
            ),
            half(
              AdminField(
                label: 'Precio ($currencySymbol)',
                controller: _price,
                required: true,
                hint: '19.00',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) => parsePriceToCents(v) == null ? 'Precio no válido' : null,
              ),
              AdminField(label: 'Duración', controller: _duration, hint: '8 semanas'),
            ),
            Text('INSTRUCTORA', style: AppText.kicker(color: AppColors.wine)),
            const SizedBox(height: 7),
            DropdownButtonFormField<String?>(
              initialValue: _instructorId,
              isExpanded: true,
              style: AppText.sans(size: 13, color: AppColors.wine),
              decoration: const InputDecoration(
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                border: OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: AppColors.border)),
                enabledBorder:
                    OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: AppColors.border)),
              ),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('Sin asignar')),
                for (final i in _instructors) DropdownMenuItem<String?>(value: i.id, child: Text(i.name)),
              ],
              onChanged: (v) => setState(() => _instructorId = v),
            ),
            const SizedBox(height: 14),
            AdminField(label: 'URL de la imagen', controller: _image, hint: 'https://...', validator: validUrl),
            AdminField(label: 'Video de presentación (público)', controller: _sampleVideo, hint: 'https://drive.google.com/file/d/.../view', validator: validateVideoUrl),
            AdminSwitch(
              label: 'Publicado', help: 'Visible en el catálogo. Desactívalo para guardar como borrador.',
              value: _published, onChanged: (v) => setState(() => _published = v),
            ),
            AdminSwitch(
              label: 'Curso destacado',
              help: 'Aparece en la portada (máximo 3 se muestran).',
              value: _featured,
              onChanged: (v) => setState(() => _featured = v),
            ),
            const SizedBox(height: 10),
            MoveaButton(
              label: widget.isNew ? 'Crear curso' : 'Guardar cambios',
              leadingIcon: LucideIcons.check,
              loading: _saving,
              fullWidth: true,
              onPressed: _saveCourse,
            ),
          ],
        ),
      ),
    );

    final syllabus = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Text('Temario', style: AppText.display(30, color: AppColors.wine))),
          if (!widget.isNew)
            MoveaButton(label: 'Módulo', leadingIcon: LucideIcons.plus, onPressed: () => _editModule()),
        ]),
        const SizedBox(height: 6),
        Text(
          widget.isNew
              ? 'Guarda el curso para poder añadir módulos y clases.'
              : 'Un curso contiene módulos; cada módulo contiene clases en video. '
                  'Marca alguna clase como "muestra gratuita" para que se pueda ver sin comprar.',
          style: AppText.sans(size: 12, color: AppColors.mutedAlt, height: 1.6),
        ),
        const SizedBox(height: 18),
        if (!widget.isNew && _modules.isEmpty)
          const EmptyState(title: 'Sin módulos', message: 'Añade el primer módulo del curso.'),
        for (var i = 0; i < _modules.length; i++)
          _ModuleCard(
            index: i,
            module: _modules[i],
            onEdit: () => _editModule(_modules[i]),
            onDelete: () => _deleteModule(_modules[i]),
            onAddLesson: () => _editLesson(_modules[i]),
            onEditLesson: (l) => _editLesson(_modules[i], l),
            onDeleteLesson: _deleteLesson,
          ),
      ],
    );

    return SectionWrap(
      padding: const EdgeInsets.only(top: 40, bottom: 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextLink(label: 'Volver a administración', icon: LucideIcons.arrowLeft, onTap: () => context.go('/admin')),
          ),
          const SizedBox(height: 26),
          const Kicker('Administración · Curso'),
          const SizedBox(height: 14),
          Text(
            widget.isNew ? 'Nuevo curso' : (_title.text.isEmpty ? 'Editar curso' : _title.text),
            style: AppText.display(clampVw(context, 34, 4, 52), color: AppColors.heading, height: 1.05),
          ),
          if (!widget.isNew) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextLink(
                label: 'Ver ficha pública',
                icon: LucideIcons.externalLink,
                onTap: () => context.go('/course/${widget.courseId}'),
              ),
            ),
          ],
          const SizedBox(height: 32),
          if (mobile)
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [form, const SizedBox(height: 40), syllabus])
          else
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 10, child: form),
              const SizedBox(width: 40),
              Expanded(flex: 11, child: syllabus),
            ]),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({
    required this.index,
    required this.module,
    required this.onEdit,
    required this.onDelete,
    required this.onAddLesson,
    required this.onEditLesson,
    required this.onDeleteLesson,
  });

  final int index;
  final CourseModule module;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onAddLesson;
  final void Function(Lesson) onEditLesson;
  final void Function(Lesson) onDeleteLesson;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.border)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: const Color(0xFFF8EEF1),
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('MÓDULO ${index + 1}', style: AppText.kicker()),
                    const SizedBox(height: 4),
                    Text(module.title, style: AppText.serif(size: 18, color: AppColors.wine)),
                    Text(
                      '${module.lessons.length} clases · ${formatTotalDuration(module.totalSeconds)}',
                      style: AppText.sans(size: 10, color: AppColors.mutedSoft),
                    ),
                  ]),
                ),
                AdminIconAction(icon: LucideIcons.pencil, tooltip: 'Editar módulo', onTap: onEdit),
                AdminIconAction(icon: LucideIcons.trash2, tooltip: 'Eliminar módulo', onTap: onDelete, danger: true),
              ]),
            ),
            for (final l in module.lessons)
              Container(
                padding: const EdgeInsets.fromLTRB(18, 10, 10, 10),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
                child: Row(children: [
                  Icon(
                    l.videoUrl == null ? LucideIcons.videoOff : LucideIcons.playCircle,
                    size: 16,
                    color: l.videoUrl == null ? AppColors.mutedLight : AppColors.rose,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(l.title, style: AppText.sans(size: 13, color: AppColors.wine))),
                  if (l.isFreeSample)
                    Container(
                      margin: const EdgeInsets.only(right: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(color: AppColors.cardRose, borderRadius: BorderRadius.circular(20)),
                      child: Text('GRATIS',
                          style: AppText.sans(size: 8, color: AppColors.rose, weight: FontWeight.w700, letterSpacingEm: 0.1)),
                    ),
                  Text(formatDuration(l.durationSeconds), style: AppText.sans(size: 11, color: AppColors.mutedSoft)),
                  const SizedBox(width: 6),
                  AdminIconAction(icon: LucideIcons.pencil, tooltip: 'Editar clase', onTap: () => onEditLesson(l)),
                  AdminIconAction(
                    icon: LucideIcons.trash2,
                    tooltip: 'Eliminar clase',
                    onTap: () => onDeleteLesson(l),
                    danger: true,
                  ),
                ]),
              ),
            Container(
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              alignment: Alignment.centerLeft,
              child: TextLink(label: 'Añadir clase', icon: LucideIcons.plus, onTap: onAddLesson),
            ),
          ],
        ),
      );
}

class _ModuleDialog extends StatefulWidget {
  const _ModuleDialog({required this.courseId, this.module});
  final String courseId;
  final CourseModule? module;

  @override
  State<_ModuleDialog> createState() => _ModuleDialogState();
}

class _ModuleDialogState extends State<_ModuleDialog> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.module?.title);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final res = await Api.saveModule(CourseModule(
      id: widget.module?.id ?? '',
      courseId: widget.courseId,
      title: _title.text.trim(),
      sortOrder: widget.module?.sortOrder ?? 0,
    ));
    if (!mounted) return;
    if (res.hasError) {
      setState(() {
        _saving = false;
        _error = res.error;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => AdminDialog(
        title: widget.module == null ? 'Nuevo módulo' : 'Editar módulo',
        formKey: _form,
        saving: _saving,
        error: _error,
        onSave: _save,
        maxWidth: 440,
        children: [AdminField(label: 'Título', controller: _title, required: true, hint: 'Fundamentos y postura')],
      );
}

class _LessonDialog extends StatefulWidget {
  const _LessonDialog({required this.moduleId, this.lesson});
  final String moduleId;
  final Lesson? lesson;

  @override
  State<_LessonDialog> createState() => _LessonDialogState();
}

class _LessonDialogState extends State<_LessonDialog> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.lesson?.title);
  late final _duration =
      TextEditingController(text: widget.lesson == null ? '' : durationToInput(widget.lesson!.durationSeconds));
  late final _video = TextEditingController(text: widget.lesson?.videoUrl);
  late bool _free = widget.lesson?.isFreeSample ?? false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _duration.dispose();
    _video.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final res = await Api.saveLesson(Lesson(
      id: widget.lesson?.id ?? '',
      moduleId: widget.moduleId,
      title: _title.text.trim(),
      durationSeconds: parseDuration(_duration.text)!,
      videoUrl: _video.text.trim().isEmpty ? null : _video.text.trim(),
      isFreeSample: _free,
      sortOrder: widget.lesson?.sortOrder ?? 0,
    ));
    if (!mounted) return;
    if (res.hasError) {
      setState(() {
        _saving = false;
        _error = res.error;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => AdminDialog(
        title: widget.lesson == null ? 'Nueva clase' : 'Editar clase',
        formKey: _form,
        saving: _saving,
        error: _error,
        onSave: _save,
        children: [
          AdminField(label: 'Título', controller: _title, required: true),
          AdminField(
            label: 'Duración (min:seg)',
            controller: _duration,
            required: true,
            hint: '7:30',
            validator: (v) => parseDuration(v) == null ? 'Formato mm:ss, por ejemplo 7:30' : null,
          ),
          AdminField(label: 'Enlace de YouTube, Google Drive o video', controller: _video, hint: 'https://drive.google.com/file/d/.../view', validator: validateVideoUrl),
          DriveUploadButton(onUploaded: (url) => setState(() => _video.text = url)),
          AdminSwitch(
            label: 'Muestra gratuita',
            help: 'Se puede ver sin comprar el curso.',
            value: _free,
            onChanged: (v) => setState(() => _free = v),
          ),
        ],
      );
}
