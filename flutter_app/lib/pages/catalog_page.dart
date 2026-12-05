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
import '../widgets/course_card.dart';
import '../widgets/states.dart';

const _all = 'Todos';

/// Equivalente a src/pages/CatalogPage.tsx
class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key, this.initialQuery = ''});
  final String initialQuery;

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  List<Course> _courses = [];
  List<CoursePackage> _packages = [];
  bool _loading = true;
  String? _error;
  bool _showFilters = false;

  late final TextEditingController _search = TextEditingController(text: widget.initialQuery);
  String _filterStyle = _all;
  String _filterLevel = _all;
  String _filterInstructor = _all;
  double _priceMax = 100;
  bool _packagesTab = false;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    _load();
  }

  @override
  void didUpdateWidget(covariant CatalogPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialQuery != widget.initialQuery) _search.text = widget.initialQuery;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final (c, p) = await (Api.fetchCourses(), Api.fetchPackages()).wait;
    if (!mounted) return;
    setState(() {
      _error = c.error ?? p.error;
      _courses = c.data;
      _packages = p.data;
      _loading = false;
    });
  }

  List<String> _unique(Iterable<String?> values) => [_all, ...values.whereType<String>().toSet()];

  List<Course> get _filtered {
    final q = _search.text.toLowerCase();
    return _courses.where((c) {
      if (q.isNotEmpty) {
        final match = c.title.toLowerCase().contains(q) ||
            c.style.toLowerCase().contains(q) ||
            (c.instructor?.name ?? '').toLowerCase().contains(q) ||
            (c.description ?? '').toLowerCase().contains(q);
        if (!match) return false;
      }
      if (_filterStyle != _all && c.style != _filterStyle) return false;
      if (_filterLevel != _all && c.level != _filterLevel) return false;
      if (_filterInstructor != _all && c.instructor?.name != _filterInstructor) return false;
      if (c.priceCents / 100 > _priceMax) return false;
      return true;
    }).toList();
  }

  int get _activeFilters =>
      (_filterStyle != _all ? 1 : 0) +
      (_filterLevel != _all ? 1 : 0) +
      (_filterInstructor != _all ? 1 : 0) +
      (_priceMax < 100 ? 1 : 0);

  void _clearFilters() => setState(() {
        _filterStyle = _all;
        _filterLevel = _all;
        _filterInstructor = _all;
        _priceMax = 100;
        _search.clear();
      });

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);

    return SectionWrap(
      padding: const EdgeInsets.only(top: 50, bottom: 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Kicker('Cursos Movea'),
          const SizedBox(height: 20),
          EmTitle(const [('Encuentra tu\n', false), ('próximo curso.', true)], size: clampVw(context, 41, 5, 66)),
          const SizedBox(height: 44),
          _Tabs(
            labels: const ['Cursos', 'Paquetes'],
            selected: _packagesTab ? 1 : 0,
            onSelect: (i) => setState(() => _packagesTab = i == 1),
          ),
          const SizedBox(height: 28),
          if (!_packagesTab) ..._buildCourses(mobile) else ..._buildPackages(mobile),
        ],
      ),
    );
  }

  List<Widget> _buildCourses(bool mobile) {
    final filtered = _filtered;
    final searchBox = _SearchInput(controller: _search);
    final filterBtn = _FilterToggle(
      active: _activeFilters,
      open: _showFilters,
      onTap: () => setState(() => _showFilters = !_showFilters),
    );

    return [
      if (mobile)
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          searchBox,
          const SizedBox(height: 12),
          Align(alignment: Alignment.centerLeft, child: filterBtn),
        ])
      else
        Row(children: [Expanded(child: searchBox), const SizedBox(width: 14), filterBtn]),
      AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        alignment: Alignment.topCenter,
        child: _showFilters ? _buildFilterPanel() : const SizedBox(width: double.infinity),
      ),
      const SizedBox(height: 24),
      if (_loading)
        const Spinner(label: 'Cargando cursos...')
      else if (_error != null)
        ErrorState(message: _error!, onRetry: _load)
      else if (filtered.isEmpty)
        EmptyState(
          title: 'No encontramos cursos',
          message: 'Prueba con otros filtros o términos de búsqueda.',
          action: MoveaButton(label: 'Limpiar filtros', onPressed: _clearFilters),
        )
      else ...[
        Text(
          '${filtered.length} ${filtered.length == 1 ? 'curso' : 'cursos'}',
          style: AppText.sans(size: 11, color: AppColors.mutedSoft, letterSpacingEm: 0.04),
        ),
        const SizedBox(height: 18),
        CourseGrid(courses: filtered),
      ],
    ];
  }

  Widget _buildFilterPanel() {
    Widget group(String label, List<String> options, String value, ValueChanged<String> onSelect) => Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label.toUpperCase(),
                  style: AppText.sans(size: 10, color: AppColors.wine, weight: FontWeight.w600, letterSpacingEm: 0.13)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final o in options) _Chip(label: o, active: o == value, onTap: () => onSelect(o)),
                ],
              ),
            ],
          ),
        );

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 6),
      decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          group('Estilo', _unique(_courses.map((c) => c.style)), _filterStyle, (v) => setState(() => _filterStyle = v)),
          group('Nivel', _unique(_courses.map((c) => c.level)), _filterLevel, (v) => setState(() => _filterLevel = v)),
          group('Instructor', _unique(_courses.map((c) => c.instructor?.name)), _filterInstructor,
              (v) => setState(() => _filterInstructor = v)),
          Text.rich(TextSpan(children: [
            TextSpan(
              text: 'PRECIO MÁXIMO: ',
              style: AppText.sans(size: 10, color: AppColors.wine, weight: FontWeight.w600, letterSpacingEm: 0.13),
            ),
            TextSpan(
              text: '$currencySymbol ${_priceMax.round()}',
              style: AppText.sans(size: 12, color: AppColors.rose, weight: FontWeight.w700),
            ),
          ])),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Slider(
              min: 10,
              max: 100,
              divisions: 18,
              value: _priceMax,
              onChanged: (v) => setState(() => _priceMax = v),
            ),
          ),
          if (_activeFilters > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: TextLink(label: 'Limpiar filtros', icon: LucideIcons.x, onTap: _clearFilters),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildPackages(bool mobile) {
    if (_loading) return const [Spinner(label: 'Cargando paquetes...')];
    if (_error != null) return [ErrorState(message: _error!, onRetry: _load)];
    if (_packages.isEmpty) {
      return const [
        EmptyState(title: 'Sin paquetes disponibles', message: 'Vuelve pronto para encontrar ofertas especiales.'),
      ];
    }
    return [
      ResponsiveGrid(
        columns: mobile ? 1 : 2,
        gap: 22,
        children: [for (final p in _packages) _PackageCard(pkg: p)],
      ),
    ];
  }
}

// ---------------------------------------------------------------------------

/// Pestañas con subrayado (`.catalog-tabs`, mismo lenguaje que `.course-tabs`).
class _Tabs extends StatelessWidget {
  const _Tabs({required this.labels, required this.selected, required this.onSelect});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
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
      );
}

class _SearchInput extends StatelessWidget {
  const _SearchInput({required this.controller});
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => Container(
        height: 49,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.border)),
        child: Row(
          children: [
            const Icon(LucideIcons.search, size: 17, color: AppColors.rose),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: controller,
                style: AppText.sans(size: 13, color: AppColors.wine),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: 'Busca por nombre, estilo o instructor',
                  hintStyle: AppText.sans(size: 13, color: const Color(0xFFB99AA8)),
                ),
              ),
            ),
            if (controller.text.isNotEmpty)
              Clickable(onTap: controller.clear, child: const Icon(LucideIcons.x, size: 15, color: AppColors.wine)),
          ],
        ),
      );
}

class _FilterToggle extends StatelessWidget {
  const _FilterToggle({required this.active, required this.open, required this.onTap});
  final int active;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final highlighted = active > 0 || open;
    return HoverBuilder(
      onTap: onTap,
      builder: (context, hovered) => AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 49,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: highlighted ? AppColors.wine : (hovered ? AppColors.cardRose : AppColors.surface),
          border: Border.all(color: highlighted ? AppColors.wine : AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.slidersHorizontal, size: 16, color: highlighted ? Colors.white : AppColors.wine),
            const SizedBox(width: 10),
            Text('Filtros', style: AppText.sans(size: 11, color: highlighted ? Colors.white : AppColors.wine)),
            if (active > 0) ...[
              const SizedBox(width: 8),
              Container(
                width: 17,
                height: 17,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: AppColors.rose, shape: BoxShape.circle),
                child: Text('$active', style: AppText.sans(size: 9, color: Colors.white, weight: FontWeight.w700)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => HoverBuilder(
        onTap: onTap,
        builder: (context, hovered) => AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: active ? AppColors.wine : (hovered ? AppColors.cardRose : Colors.transparent),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: active ? AppColors.wine : const Color(0xFFDCC3CE)),
          ),
          child: Text(label, style: AppText.sans(size: 11, color: active ? Colors.white : AppColors.navLink)),
        ),
      );
}

class _PackageCard extends StatefulWidget {
  const _PackageCard({required this.pkg});
  final CoursePackage pkg;

  @override
  State<_PackageCard> createState() => _PackageCardState();
}

class _PackageCardState extends State<_PackageCard> {
  bool _added = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pkg = widget.pkg;
    final cart = context.watch<CartController>();
    final owned = context.watch<LibraryController>().ownsPackage(pkg);
    final inCart = cart.hasItem('package', pkg.id) || owned;

    void handleAdd() {
      if (inCart) return;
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

    return HoverBuilder(
      cursor: SystemMouseCursors.basic,
      builder: (context, hovered) => AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        transform: Matrix4.translationValues(0, hovered ? -6 : 0, 0),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.border),
          boxShadow: hovered ? const [BoxShadow(color: Color(0x222A061C), blurRadius: 30, offset: Offset(0, 18))] : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 230,
              child: ClipRect(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedScale(
                      scale: hovered ? 1.04 : 1,
                      duration: const Duration(milliseconds: 450),
                      child: MoveaImage(pkg.imageUrl, saturation: 0.65),
                    ),
                    Positioned(
                      top: 16,
                      left: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                        color: AppColors.wine,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(LucideIcons.package, size: 14, color: Colors.white),
                          const SizedBox(width: 6),
                          Text('PAQUETE',
                              style: AppText.sans(size: 9, color: Colors.white, letterSpacingEm: 0.16, weight: FontWeight.w600)),
                        ]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Clickable(
                      onTap: () => context.go('/package/${pkg.id}'),
                      child: Text(pkg.title, style: AppText.serif(size: 27, color: AppColors.wine)),
                    ),
                    if (pkg.description != null) ...[
                      const SizedBox(height: 8),
                      Text(pkg.description!, style: AppText.sans(size: 12, color: AppColors.mutedAlt, height: 1.6)),
                    ],
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final c in pkg.courses)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(color: AppColors.cardRose, borderRadius: BorderRadius.circular(20)),
                            child: Text(c.title, style: AppText.sans(size: 10, color: AppColors.wine)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextLink(label: 'Ver qué incluye', onTap: () => context.go('/package/${pkg.id}')),
                    const Spacer(),
                    const SizedBox(height: 20),
                    const HairLine(),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(formatPrice(pkg.priceCents), style: AppText.serif(size: 23, color: AppColors.wine)),
                              Text('${pkg.courses.length} cursos incluidos',
                                  style: AppText.sans(size: 9, color: const Color(0xFFA98A97))),
                            ],
                          ),
                        ),
                        AddButton(
                          label: owned ? 'Ya lo tienes' : inCart ? 'En carrito' : (_added ? 'Añadido' : 'Añadir'),
                          icon: inCart || _added ? LucideIcons.checkCircle2 : LucideIcons.shoppingBag,
                          inCart: inCart,
                          onTap: handleAdd,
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
