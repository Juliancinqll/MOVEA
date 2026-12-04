import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/models.dart';
import '../models/promotions.dart';
import '../services/api.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import 'admin_forms.dart';
import 'common.dart';
import 'states.dart';

/// Administración → Pagos: suscripciones (activar / cancelar) y compras de los alumnos.
class AdminPaymentsPanel extends StatefulWidget {
  const AdminPaymentsPanel({super.key});

  @override
  State<AdminPaymentsPanel> createState() => _AdminPaymentsPanelState();
}

class _AdminPaymentsPanelState extends State<AdminPaymentsPanel> {
  List<StudentSubscription> _subs = [];
  List<StudentPurchase> _purchases = [];
  bool _showPurchases = false;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  String _search = '';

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
    final (subs, purchases) = await (Api.fetchAllSubscriptions(), Api.fetchAllPurchases()).wait;
    if (!mounted) return;
    setState(() {
      _subs = subs.data;
      _purchases = purchases.data;
      _error = subs.error ?? purchases.error;
      _loading = false;
    });
  }

  Future<void> _toggle(StudentSubscription row, bool activate) async {
    final ok = await confirmAction(
      context,
      title: activate ? 'Activar suscripción' : 'Cancelar suscripción',
      message: '${row.student.email}\n\n'
          '${activate ? 'Tendrá acceso a todos los cursos por ${Promotions.periodDays} días, sin cobro. Esta acción no procesa ningún pago.' : 'Perderá el acceso a los cursos de la suscripción ahora mismo.'}',
      confirmLabel: activate ? 'Activar' : 'Cancelar suscripción',
      icon: activate ? LucideIcons.userCheck : LucideIcons.userX,
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    final error = await Api.setSubscriptionAccess(row.student.id, activate);
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _saving = false;
        _error = error;
      });
      return;
    }
    await _load();
    if (mounted) setState(() => _saving = false);
  }

  String _purchaseDetail(Purchase p) {
    final products = p.items.where((i) => i.itemType == 'product').toList();
    final free = p.items.any((i) => i.itemType != 'product' && i.priceCents == 0);
    final lines = [
      '${p.items.length} ${p.items.length == 1 ? 'artículo' : 'artículos'}${free ? ' · incluye primera clase gratis' : ''}',
      if (products.isNotEmpty)
        'Tienda: ${products.map((i) => '${i.name ?? 'Producto'}${i.variant != null && i.variant != Product.singleSize ? ' (${i.variant})' : ''} x${i.quantity}').join(', ')}',
      if (p.shipping != null)
        'Envío: ${p.shipping!.name} · ${p.shipping!.phone} · ${p.shipping!.address}, ${p.shipping!.city}'
            '${p.shipping!.notes.isEmpty ? '' : ' · ${p.shipping!.notes}'}',
    ];
    return lines.join('\n');
  }

  String _status(Subscription? s) {
    if (s == null) return 'Sin suscripción';
    if (!s.isActive) return 'Vencida el ${formatDate(s.currentPeriodEnd)}';
    return s.canceled
        ? 'Cancelada · acceso hasta el ${formatDate(s.currentPeriodEnd)}'
        : 'Activa hasta el ${formatDate(s.currentPeriodEnd)}';
  }

  Widget _tabButton(String label, bool selected, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 22),
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.only(bottom: 6),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: selected ? AppColors.rose : Colors.transparent, width: 2)),
            ),
            child: Text(label,
                style: AppText.sans(size: 13, color: selected ? AppColors.wine : AppColors.mutedSoft, weight: FontWeight.w600)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Spinner(label: 'Cargando pagos...');
    final query = _search.trim();
    bool match(String email, String? name) => '$email ${name ?? ''}'.toLowerCase().contains(query);
    final subs = _subs.where((r) => match(r.student.email, r.student.displayName)).toList();
    final purchases = _purchases.where((r) => match(r.student.email, r.student.displayName)).toList();
    final revenue = _purchases.fold<int>(0, (s, p) => s + p.purchase.totalCents) +
        _subs.fold<int>(0, (s, r) => s + (r.subscription?.paidCents ?? 0));
    final activeCount = _subs.where((r) => r.subscription?.isActive ?? false).length;

    OutlineInputBorder border(Color c) =>
        OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: c));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
        'Pagos simulados: aquí se registran las compras y suscripciones, pero no se cobra dinero real.',
        style: AppText.sans(size: 13, color: AppColors.mutedAlt, height: 1.6),
      ),
      const SizedBox(height: 12),
      Text(
        '$activeCount ${activeCount == 1 ? 'suscripción activa' : 'suscripciones activas'} · '
        '${_purchases.length} ${_purchases.length == 1 ? 'compra' : 'compras'} · ${formatPrice(revenue)} registrados',
        style: AppText.sans(size: 12, color: AppColors.wine, weight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: TextLink(label: 'Actualizar', icon: null, onTap: _saving ? null : _load),
      ),
      if (_error != null) ErrorState(message: _error!, onRetry: _load),
      const SizedBox(height: 14),
      Row(children: [
        _tabButton('Suscripciones', !_showPurchases, () => setState(() => _showPurchases = false)),
        _tabButton('Compras', _showPurchases, () => setState(() => _showPurchases = true)),
      ]),
      const SizedBox(height: 16),
      TextField(
        style: AppText.sans(size: 13, color: AppColors.wine),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          hintText: 'Buscar por nombre o correo',
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          hintStyle: AppText.sans(size: 13, color: const Color(0xFFB99AA8)),
          border: border(AppColors.border),
          enabledBorder: border(AppColors.border),
          focusedBorder: border(AppColors.rose),
        ),
        onChanged: (v) => setState(() => _search = v.toLowerCase()),
      ),
      const SizedBox(height: 16),
      if (_saving) const LinearProgressIndicator(minHeight: 3, color: AppColors.rose, backgroundColor: AppColors.border),
      if (!_showPurchases) ...[
        if (subs.isEmpty)
          const EmptyState(title: 'Sin alumnos', message: 'Aparecerán cuando creen su cuenta e ingresen a Movea.'),
        for (final r in subs)
          _Row(
            title: r.student.displayName?.isNotEmpty == true ? r.student.displayName! : r.student.email,
            subtitle: r.student.email,
            detail: _status(r.subscription),
            highlight: r.subscription?.isActive ?? false,
            action: (r.subscription?.isActive ?? false) && !(r.subscription?.canceled ?? false)
                ? 'Cancelar'
                : 'Activar',
            onAction: _saving
                ? null
                : () => _toggle(r, !((r.subscription?.isActive ?? false) && !(r.subscription?.canceled ?? false))),
          ),
      ] else ...[
        if (purchases.isEmpty)
          const EmptyState(title: 'Sin compras', message: 'Las compras de los alumnos aparecerán aquí.'),
        for (final r in purchases)
          _Row(
            title: r.student.displayName?.isNotEmpty == true ? r.student.displayName! : r.student.email,
            subtitle: '${r.student.email} · ${formatDate(r.purchase.createdAt)}',
            detail: _purchaseDetail(r.purchase),
            trailing: formatPrice(r.purchase.totalCents),
          ),
      ],
    ]);
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    required this.subtitle,
    required this.detail,
    this.trailing,
    this.action,
    this.onAction,
    this.highlight = false,
  });

  final String title;
  final String subtitle;
  final String detail;
  final String? trailing;
  final String? action;
  final VoidCallback? onAction;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.border)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppText.serif(size: 16, color: AppColors.wine)),
            const SizedBox(height: 3),
            Text(subtitle, style: AppText.sans(size: 11, color: AppColors.mutedSoft)),
            const SizedBox(height: 5),
            Text(detail,
                style: AppText.sans(
                    size: 11,
                    color: highlight ? AppColors.rose : AppColors.muted,
                    weight: highlight ? FontWeight.w600 : FontWeight.w400)),
          ]),
        ),
        if (trailing != null) Text(trailing!, style: AppText.serif(size: 18, color: AppColors.wine)),
        if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
      ]),
    );
  }
}
