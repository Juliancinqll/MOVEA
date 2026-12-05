import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/api.dart';
import '../state/ui_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/admin_forms.dart';
import '../widgets/admin_access_panel.dart';
import '../widgets/admin_payments_panel.dart';
import '../widgets/admin_product_dialog.dart';
import '../widgets/admin_promotions_panel.dart';
import '../widgets/common.dart';
import '../widgets/states.dart';

/// Panel de administración: cursos, instructoras y paquetes.
/// Los módulos y clases se gestionan dentro de cada curso (AdminCoursePage).
class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  int _tab = 0;
  List<Course> _courses = [];
  List<Instructor> _instructors = [];
  List<CoursePackage> _packages = [];
  List<Product> _products = [];
  bool _loading = true;
  String? _error;
  bool _importing = false;

  Future<void> _importCatalog() async {
    final confirmed = await confirmAction(
      context,
      title: 'Cargar ejemplos',
      message: 'Se crearán cursos de ejemplo como borradores. Los registros existentes no se sobrescriben. Revisa imágenes, videos y precios antes de publicar.',
      confirmLabel: 'Cargar',
      icon: LucideIcons.download,
    );
    if (!confirmed || !mounted) return;
    setState(() => _importing = true);
    final error = await Api.backend.importDemoCatalog();
    if (!mounted) return;
    setState(() => _importing = false);
    _toast(error ?? 'Ejemplos cargados como borradores');
    if (error == null) await _load();
  }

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
    final (c, i, p, pr) = await (Api.fetchCourses(), Api.fetchInstructors(), Api.fetchPackages(), Api.fetchProducts()).wait;
    if (!mounted) return;
    setState(() {
      _error = c.error ?? i.error ?? p.error ?? pr.error;
      _products = pr.data;
      _courses = c.data;
      _instructors = i.data;
      _packages = p.data;
      _loading = false;
    });
  }

  void _toast(String m) => context.read<UiController>().showToast(m);

  Future<void> _afterDelete(String? err, String ok) async {
    _toast(err ?? ok);
    if (err == null) await _load();
  }

  // ------------------------------------------------------------- Acciones

  Future<void> _deleteCourse(Course c) async {
    final ok = await confirmDelete(
      context,
      title: '¿Eliminar "${c.title}"?',
      message: 'Se borrarán también sus módulos y clases, y se quitará de los paquetes. Esta acción no se puede deshacer.',
    );
    if (ok) await _afterDelete(await Api.deleteCourse(c.id), 'Curso eliminado');
  }

  Future<void> _editInstructor([Instructor? i]) async {
    final saved = await showDialog<bool>(context: context, builder: (_) => _InstructorDialog(instructor: i));
    if (saved == true) {
      _toast(i == null ? 'Instructora creada' : 'Instructora actualizada');
      await _load();
    }
  }

  Future<void> _deleteInstructor(Instructor i) async {
    final count = _courses.where((c) => c.instructorId == i.id).length;
    final ok = await confirmDelete(
      context,
      title: '¿Eliminar a ${i.name}?',
      message: count == 0
          ? 'Esta acción no se puede deshacer.'
          : 'Tiene $count ${count == 1 ? 'curso asignado' : 'cursos asignados'}; quedarán sin instructora.',
    );
    if (ok) await _afterDelete(await Api.deleteInstructor(i.id), 'Instructora eliminada');
  }

  Future<void> _editPackage([CoursePackage? p]) async {
    final saved =
        await showDialog<bool>(context: context, builder: (_) => _PackageDialog(package: p, courses: _courses));
    if (saved == true) {
      _toast(p == null ? 'Paquete creado' : 'Paquete actualizado');
      await _load();
    }
  }

  Future<void> _editProduct([Product? p]) async {
    final saved = await showDialog<bool>(context: context, builder: (_) => AdminProductDialog(product: p));
    if (saved == true) {
      _toast(p == null ? 'Producto creado' : 'Producto actualizado');
      await _load();
    }
  }

  Future<void> _deleteProduct(Product p) async {
    final ok = await confirmDelete(
      context,
      title: '¿Eliminar "${p.name}"?',
      message: 'Los pedidos ya hechos conservan el nombre del producto. Esta acción no se puede deshacer.',
    );
    if (ok) await _afterDelete(await Api.deleteProduct(p.id), 'Producto eliminado');
  }

  Future<void> _deletePackage(CoursePackage p) async {
    final ok = await confirmDelete(
      context,
      title: '¿Eliminar "${p.title}"?',
      message: 'Quienes ya lo compraron conservan sus cursos. Esta acción no se puede deshacer.',
    );
    if (ok) await _afterDelete(await Api.deletePackage(p.id), 'Paquete eliminado');
  }

  // ----------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final manual = Api.backend.manualEnrollment;
    final keys = ['courses', 'instructors', 'packages', if (manual) ...['access', 'payments'], 'promotions', 'shop'];
    final key = keys[_tab.clamp(0, keys.length - 1)];
    final (newLabel, onNew) = switch (key) {
      'courses' => ('Nuevo curso', () => context.go('/admin/course/new')),
      'instructors' => ('Nueva instructora', () => _editInstructor()),
      'shop' => ('Nuevo producto', () => _editProduct()),
      _ => ('Nuevo paquete', () => _editPackage()),
    };

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Kicker('Administración'),
        const SizedBox(height: 20),
        EmTitle(const [('Panel de\n', false), ('contenido.', true)], size: clampVw(context, 41, 5, 66)),
      ],
    );

    return SectionWrap(
      padding: const EdgeInsets.only(top: 50, bottom: 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: 36),
          _AdminTabs(
            labels: [
              'Cursos (${_courses.length})',
              'Instructoras (${_instructors.length})',
              'Paquetes (${_packages.length})',
              if (Api.backend.manualEnrollment) 'Alumnos y accesos',
              if (Api.backend.manualEnrollment) 'Pagos',
              'Promociones',
              'Ropa y accesorios (${_products.length})',
            ],
            selected: _tab,
            onSelect: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 22),
          if (const ['courses', 'instructors', 'packages', 'shop'].contains(key)) Align(
            alignment: mobile ? Alignment.centerLeft : Alignment.centerRight,
            child: MoveaButton(label: newLabel, leadingIcon: LucideIcons.plus, onPressed: onNew),
          ),
          const SizedBox(height: 22),
          if (key == 'courses' && manual)
            Align(
              alignment: Alignment.centerLeft,
              child: TextLink(
                label: _importing ? 'Cargando ejemplos...' : 'Cargar catálogo de ejemplo',
                icon: null,
                onTap: _importing ? null : _importCatalog,
              ),
            ),
          if (key == 'access') const AdminAccessPanel()
          else if (key == 'payments') const AdminPaymentsPanel()
          else if (key == 'promotions') const AdminPromotionsPanel()
          else
          if (_loading)
            const Spinner(label: 'Cargando contenido...')
          else if (_error != null)
            ErrorState(message: _error!, onRetry: _load)
          else
            ...switch (key) {
              'courses' => _courses.isEmpty
                  ? [const EmptyState(title: 'Sin cursos', message: 'Crea el primer curso del catálogo.')]
                  : [
                      for (final c in _courses)
                        _AdminRow(
                          image: c.imageUrl,
                          title: c.title,
                          subtitle: [
                            '${c.style} · ${c.level}',
                            c.instructor?.name ?? 'Sin instructora',
                          ].join(' · '),
                          trailing: formatPrice(c.priceCents),
                          badge: !c.isPublished ? 'Borrador' : c.isFeatured ? 'Destacado' : null,
                          onTap: () => context.go('/admin/course/${c.id}'),
                          onEdit: () => context.go('/admin/course/${c.id}'),
                          onDelete: () => _deleteCourse(c),
                        ),
                    ],
              'instructors' => _instructors.isEmpty
                  ? [const EmptyState(title: 'Sin instructoras', message: 'Añade a las personas que imparten los cursos.')]
                  : [
                      for (final i in _instructors)
                        _AdminRow(
                          image: i.avatarUrl,
                          round: true,
                          title: i.name,
                          subtitle: i.bio ?? '',
                          trailing:
                              '${_courses.where((c) => c.instructorId == i.id).length} cursos',
                          onTap: () => _editInstructor(i),
                          onEdit: () => _editInstructor(i),
                          onDelete: () => _deleteInstructor(i),
                        ),
                    ],
              'shop' => _products.isEmpty
                  ? [const EmptyState(title: 'Sin productos', message: 'Agrega ropa o accesorios con sus fotos, tallas y stock.')]
                  : [
                      for (final p in _products)
                        _AdminRow(
                          image: p.cover,
                          title: p.name,
                          subtitle: [
                            Product.categories[p.category] ?? p.category,
                            p.sizes.isEmpty ? 'Talla única' : p.sizes.join(' · '),
                            p.soldOut ? 'Agotado' : '${p.totalStock} en stock',
                          ].join(' · '),
                          trailing: formatPrice(p.priceCents),
                          badge: !p.isPublished ? 'Borrador' : null,
                          onTap: () => _editProduct(p),
                          onEdit: () => _editProduct(p),
                          onDelete: () => _deleteProduct(p),
                        ),
                    ],
              _ => _packages.isEmpty
                  ? [const EmptyState(title: 'Sin paquetes', message: 'Agrupa varios cursos en un paquete con precio especial.')]
                  : [
                      for (final p in _packages)
                        _AdminRow(
                          image: p.imageUrl,
                          title: p.title,
                          subtitle: p.courses.isEmpty ? 'Sin cursos' : p.courses.map((c) => c.title).join(' · '),
                          trailing: formatPrice(p.priceCents),
                          onTap: () => _editPackage(p),
                          onEdit: () => _editPackage(p),
                          onDelete: () => _deletePackage(p),
                        ),
                    ],
            },
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _AdminTabs extends StatelessWidget {
  const _AdminTabs({required this.labels, required this.selected, required this.onSelect});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < labels.length; i++) ...[
                if (i > 0) const SizedBox(width: 25),
                Clickable(
                  onTap: () => onSelect(i),
                  child: Container(
                    padding: const EdgeInsets.only(bottom: 15),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: i == selected ? AppColors.rose : Colors.transparent, width: 1.5),
                      ),
                    ),
                    child: Text(
                      labels[i].toUpperCase(),
                      style: AppText.sans(
                        size: 10,
                        letterSpacingEm: 0.14,
                        weight: FontWeight.w600,
                        color: i == selected ? AppColors.wine : const Color(0xFFB99AA8),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
}

class _AdminRow extends StatelessWidget {
  const _AdminRow({
    required this.title,
    required this.subtitle,
    required this.onEdit,
    required this.onDelete,
    this.onTap,
    this.image,
    this.trailing,
    this.badge,
    this.round = false,
  });

  final String title;
  final String subtitle;
  final String? image;
  final String? trailing;
  final String? badge;
  final bool round;
  final VoidCallback? onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isSmall(context);
    final thumb = SizedBox(
      width: round ? 48 : 72,
      height: 48,
      child: round ? ClipOval(child: MoveaImage(image)) : MoveaImage(image),
    );
    return HoverBuilder(
      onTap: onTap,
      builder: (context, hovered) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: hovered ? const Color(0xFFFBF3F6) : AppColors.surface,
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            thumb,
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text(title, style: AppText.serif(size: 17, color: AppColors.wine)),
                    if (badge != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: AppColors.cardRose, borderRadius: BorderRadius.circular(20)),
                        child: Text(badge!.toUpperCase(),
                            style: AppText.sans(size: 8, color: AppColors.rose, weight: FontWeight.w700, letterSpacingEm: 0.1)),
                      ),
                  ]),
                  const SizedBox(height: 3),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.sans(size: 11, color: AppColors.mutedSoft)),
                  if (mobile && trailing != null) ...[
                    const SizedBox(height: 3),
                    Text(trailing!, style: AppText.sans(size: 11, color: AppColors.wine, weight: FontWeight.w600)),
                  ],
                ],
              ),
            ),
            if (!mobile && trailing != null) ...[
              const SizedBox(width: 12),
              Text(trailing!, style: AppText.serif(size: 16, color: AppColors.wine)),
            ],
            const SizedBox(width: 8),
            AdminIconAction(icon: LucideIcons.pencil, tooltip: 'Editar', onTap: onEdit),
            AdminIconAction(icon: LucideIcons.trash2, tooltip: 'Eliminar', onTap: onDelete, danger: true),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- Diálogos

class _InstructorDialog extends StatefulWidget {
  const _InstructorDialog({this.instructor});
  final Instructor? instructor;

  @override
  State<_InstructorDialog> createState() => _InstructorDialogState();
}

class _InstructorDialogState extends State<_InstructorDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.instructor?.name);
  late final _bio = TextEditingController(text: widget.instructor?.bio);
  late final _avatar = TextEditingController(text: widget.instructor?.avatarUrl);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    _avatar.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final res = await Api.saveInstructor(Instructor(
      id: widget.instructor?.id ?? '',
      name: _name.text.trim(),
      bio: _bio.text.trim().isEmpty ? null : _bio.text.trim(),
      avatarUrl: _avatar.text.trim().isEmpty ? null : _avatar.text.trim(),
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
        title: widget.instructor == null ? 'Nueva instructora' : 'Editar instructora',
        formKey: _form,
        saving: _saving,
        error: _error,
        onSave: _save,
        children: [
          AdminField(label: 'Nombre', controller: _name, required: true),
          AdminField(label: 'Biografía', controller: _bio, maxLines: 4),
          AdminField(label: 'URL de la foto', controller: _avatar, hint: 'https://...', validator: validUrl),
        ],
      );
}

class _PackageDialog extends StatefulWidget {
  const _PackageDialog({this.package, required this.courses});
  final CoursePackage? package;
  final List<Course> courses;

  @override
  State<_PackageDialog> createState() => _PackageDialogState();
}

class _PackageDialogState extends State<_PackageDialog> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.package?.title);
  late final _description = TextEditingController(text: widget.package?.description);
  late final _price =
      TextEditingController(text: widget.package == null ? '' : centsToInput(widget.package!.priceCents));
  late final _image = TextEditingController(text: widget.package?.imageUrl);
  late final Set<String> _selected = {...?widget.package?.courses.map((c) => c.id)};
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _price.dispose();
    _image.dispose();
    super.dispose();
  }

  int get _sumCents =>
      widget.courses.where((c) => _selected.contains(c.id)).fold(0, (s, c) => s + c.priceCents);

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_selected.length < 2) {
      setState(() => _error = 'Un paquete debe incluir al menos 2 cursos.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final res = await Api.savePackage(
      CoursePackage(
        id: widget.package?.id ?? '',
        title: _title.text.trim(),
        description: _description.text.trim().isEmpty ? null : _description.text.trim(),
        priceCents: parsePriceToCents(_price.text)!,
        imageUrl: _image.text.trim().isEmpty ? null : _image.text.trim(),
      ),
      _selected.toList(),
    );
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
        title: widget.package == null ? 'Nuevo paquete' : 'Editar paquete',
        formKey: _form,
        saving: _saving,
        error: _error,
        onSave: _save,
        children: [
          AdminField(label: 'Título', controller: _title, required: true),
          AdminField(label: 'Descripción', controller: _description, maxLines: 3),
          AdminField(
            label: 'Precio ($currencySymbol)',
            controller: _price,
            required: true,
            hint: '29.00',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (v) => parsePriceToCents(v) == null ? 'Precio no válido' : null,
          ),
          AdminField(label: 'URL de la imagen', controller: _image, hint: 'https://...', validator: validUrl),
          Text('CURSOS INCLUIDOS *', style: AppText.kicker(color: AppColors.wine)),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(border: Border.all(color: AppColors.border), color: Colors.white),
            child: Column(
              children: [
                for (final c in widget.courses)
                  CheckboxListTile(
                    dense: true,
                    value: _selected.contains(c.id),
                    activeColor: AppColors.rose,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(c.title, style: AppText.sans(size: 13, color: AppColors.wine)),
                    secondary: Text(formatPrice(c.priceCents), style: AppText.sans(size: 11, color: AppColors.mutedSoft)),
                    onChanged: (v) => setState(() => v == true ? _selected.add(c.id) : _selected.remove(c.id)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Precio de los cursos por separado: ${formatPrice(_sumCents)}',
            style: AppText.sans(size: 11, color: AppColors.mutedSoft),
          ),
        ],
      );
}
