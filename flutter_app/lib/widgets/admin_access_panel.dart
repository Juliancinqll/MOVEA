import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/models.dart';
import '../models/promotions.dart';
import '../utils/format.dart';
import '../services/api.dart';
import '../theme/app_theme.dart';
import 'admin_forms.dart';
import 'common.dart';
import 'states.dart';

class AdminAccessPanel extends StatefulWidget {
  const AdminAccessPanel({super.key});
  @override
  State<AdminAccessPanel> createState() => _AdminAccessPanelState();
}

class _AdminAccessPanelState extends State<AdminAccessPanel> {
  List<Profile> _students = [];
  List<Course> _courses = [];
  Set<String> _active = {};
  Set<String> _requests = {};
  Subscription? _plan;
  String? _uid;
  String? _error;
  String _search = '';
  bool _loading = true;
  bool _saving = false;
  int _request = 0;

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
    final (students, courses) =
        await (Api.backend.fetchStudents(), Api.fetchCourses()).wait;
    if (!mounted) return;
    setState(() {
      _students = students.data;
      _courses = courses.data;
      _error = students.error ?? courses.error;
      _loading = false;
    });
    if (_uid != null) await _select(_uid!);
  }

  Future<void> _select(String uid) async {
    final request = ++_request;
    setState(() {
      _uid = uid;
      _saving = true;
      _error = null;
      _active = {};
      _requests = {};
      _plan = null;
    });
    final (active, requests, plan) = await (
      Api.backend.fetchStudentEnrollments(uid),
      Api.backend.fetchAccessRequests(uid),
      Api.backend.fetchStudentSubscription(uid),
    ).wait;
    if (!mounted || request != _request) return;
    setState(() {
      _active = active.data.toSet();
      _requests = requests.data.toSet();
      _plan = plan.data;
      _error = active.error ?? requests.error;
      _saving = false;
    });
  }

  Future<void> _toggle(Course course, bool value) async {
    final uid = _uid!;
    final confirmed = await confirmAction(
      context,
      title: value ? 'Habilitar acceso' : 'Retirar acceso',
      message: '${course.title}\n${_students.firstWhere((s) => s.id == uid).email}\n\n'
          '${value ? 'Confirma que has coordinado la inscripción. Esta acción no procesa ningún pago.' : 'El alumno dejará de tener acceso a este curso dentro de Movea.'}',
      confirmLabel: value ? 'Habilitar' : 'Retirar',
      icon: value ? LucideIcons.userCheck : LucideIcons.userX,
    );
    if (!confirmed || !mounted) return;
    setState(() => _saving = true);
    final error = await Api.backend.setCourseAccess(uid, course.id, value);
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _saving = false;
        _error = error;
      });
      return;
    }
    await _select(uid);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Spinner(label: 'Cargando alumnos...');
    final query = _search.trim();
    final visible = _students.where((s) => '${s.email} ${s.displayName}'.toLowerCase().contains(query)).toList();
    OutlineInputBorder border(Color c) =>
        OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: c));
    final fieldDecoration = InputDecoration(
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      hintStyle: AppText.sans(size: 13, color: const Color(0xFFB99AA8)),
      border: border(AppColors.border),
      enabledBorder: border(AppColors.border),
      focusedBorder: border(AppColors.rose),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Selecciona un alumno para revisar sus solicitudes y habilitar o retirar cursos.',
          style: AppText.sans(size: 13, color: AppColors.mutedAlt, height: 1.6)),
      const SizedBox(height: 12),
      Align(
          alignment: Alignment.centerLeft,
          child: TextLink(label: 'Actualizar alumnos', icon: null, onTap: _saving ? null : _load)),
      if (_error != null) ErrorState(message: _error!, onRetry: _load),
      const SizedBox(height: 14),
      Text('BUSCAR', style: AppText.kicker(color: AppColors.wine)),
      const SizedBox(height: 7),
      TextField(
          style: AppText.sans(size: 13, color: AppColors.wine),
          decoration: fieldDecoration.copyWith(hintText: 'Nombre o correo'),
          onChanged: (v) => setState(() => _search = v.toLowerCase())),
      const SizedBox(height: 14),
      Text('ALUMNO', style: AppText.kicker(color: AppColors.wine)),
      const SizedBox(height: 7),
      DropdownButtonFormField<String>(
        key: ValueKey('$_uid:$_search'),
        isExpanded: true,
        initialValue: visible.any((s) => s.id == _uid) ? _uid : null,
        style: AppText.sans(size: 13, color: AppColors.wine),
        dropdownColor: AppColors.surface,
        decoration: fieldDecoration,
        items: [
          for (final s in visible)
            DropdownMenuItem(
                value: s.id,
                child: Text('${s.displayName ?? ''} · ${s.email}', overflow: TextOverflow.ellipsis))
        ],
        onChanged: _saving
            ? null
            : (uid) {
                if (uid != null) _select(uid);
              },
      ),
      if (_students.isEmpty)
        Padding(
            padding: const EdgeInsets.all(20),
            child: Text('Los alumnos aparecerán cuando creen su cuenta e ingresen a Movea.',
                style: AppText.sans(size: 12, color: AppColors.mutedSoft))),
      const SizedBox(height: 22),
      if (_saving)
        const LinearProgressIndicator(minHeight: 3, color: AppColors.rose, backgroundColor: AppColors.border),
      if (_uid != null) ...[
        Text('${_requests.length} ${_requests.length == 1 ? 'solicitud pendiente' : 'solicitudes pendientes'}',
            style: AppText.sans(size: 11, color: AppColors.mutedSoft)),
        if (_plan != null && _plan!.isActive) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            color: AppColors.cardRose,
            child: Text(
              'Este alumno tiene ${SubscriptionPlan.label(_plan!.plan)} '
              '${_plan!.canceled ? 'cancelado, con acceso' : 'activo'} hasta el ${formatDate(_plan!.currentPeriodEnd)}. '
              'Con su plan ve TODOS los cursos en su catálogo, aunque aquí no estén habilitados uno por uno. '
              'Para quitarle el acceso, cancela su plan en Pagos.',
              style: AppText.sans(size: 12, color: AppColors.wine, height: 1.5),
            ),
          ),
        ],
        const SizedBox(height: 10),
        for (final course in _courses)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.border)),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(course.title, style: AppText.serif(size: 16, color: AppColors.wine)),
                  const SizedBox(height: 4),
                  Text(
                    _requests.contains(course.id)
                        ? 'Solicitud pendiente'
                        : '${course.isPublished ? 'Publicado' : 'Borrador'}'
                            '${!_active.contains(course.id) && (_plan?.isActive ?? false) ? ' · acceso por su plan' : ''}',
                    style: AppText.sans(
                        size: 10,
                        color: _requests.contains(course.id) ? AppColors.rose : AppColors.mutedSoft,
                        weight: _requests.contains(course.id) ? FontWeight.w600 : FontWeight.w400),
                  ),
                ]),
              ),
              Switch(
                  value: _active.contains(course.id),
                  activeTrackColor: AppColors.rose,
                  onChanged: _saving ? null : (value) => _toggle(course, value)),
            ]),
          ),
        if (_courses.isEmpty)
          const EmptyState(title: 'Sin cursos', message: 'Crea un curso antes de habilitar accesos.'),
      ],
    ]);
  }
}
