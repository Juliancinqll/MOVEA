import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/promotions.dart';
import '../state/promo_controller.dart';
import '../state/ui_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import 'admin_forms.dart';
import 'common.dart';
import 'promo_card.dart';

/// Paleta de marca: Vino, Pastel y Blanco, más sus tonos de apoyo.
const _palette = ['#6B1E3A', '#E8CFE3', '#FFFFFF', '#3D1126', '#A73361', '#F4DBE5', '#FCF8F8'];

/// Administración → Promociones: precios de los planes, "primera clase gratis" y el aspecto
/// (textos, colores, enlace, visibilidad) de las tarjetas de la página de inicio.
class AdminPromotionsPanel extends StatefulWidget {
  const AdminPromotionsPanel({super.key});

  @override
  State<AdminPromotionsPanel> createState() => _AdminPromotionsPanelState();
}

class _CardEditor {
  _CardEditor(PromoCardConfig c)
      : title = TextEditingController(text: c.title),
        text = TextEditingController(text: c.text),
        action = TextEditingController(text: c.action),
        enabled = c.enabled,
        link = c.link,
        background = c.background,
        brand = c.brand,
        titleColor = c.titleColor,
        textColor = c.textColor;

  final TextEditingController title, text, action;
  bool enabled;
  String link, background, brand, titleColor, textColor;

  PromoCardConfig build() => PromoCardConfig(
        enabled: enabled,
        title: title.text,
        text: text.text,
        action: action.text,
        link: link,
        background: background,
        brand: brand,
        titleColor: titleColor,
        textColor: textColor,
      );

  void dispose() {
    title.dispose();
    text.dispose();
    action.dispose();
  }
}

class _AdminPromotionsPanelState extends State<AdminPromotionsPanel> {
  late final TextEditingController _price;
  late final TextEditingController _plusPrice;
  late final TextEditingController _percent;
  late bool _firstFree;
  late _CardEditor _free;
  late _CardEditor _month;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final s = context.read<PromoController>().settings;
    _price = TextEditingController(text: (s.monthlyPriceCents / 100).toStringAsFixed(2));
    _plusPrice = TextEditingController(text: (s.plusPriceCents / 100).toStringAsFixed(2));
    _percent = TextEditingController(text: '${s.firstMonthPercentOff}');
    _firstFree = s.firstFreeEnabled;
    _free = _CardEditor(s.freeCard);
    _month = _CardEditor(s.monthCard);
    for (final c in [_price, _plusPrice, _percent, _free.title, _free.text, _free.action, _month.title, _month.text, _month.action]) {
      c.addListener(_refresh);
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _price.dispose();
    _plusPrice.dispose();
    _percent.dispose();
    _free.dispose();
    _month.dispose();
    super.dispose();
  }

  static int? _cents(TextEditingController c) {
    final v = double.tryParse(c.text.trim().replaceAll(',', '.'));
    return v == null ? null : (v * 100).round();
  }

  int? get _priceCents => _cents(_price);

  PromoSettings _draft() => PromoSettings(
        monthlyPriceCents: _priceCents ?? -1,
        plusPriceCents: _cents(_plusPrice) ?? -1,
        firstMonthPercentOff: int.tryParse(_percent.text.trim()) ?? -1,
        firstFreeEnabled: _firstFree,
        freeCard: _free.build(),
        monthCard: _month.build(),
      );

  Future<void> _save() async {
    final draft = _draft();
    final invalid = draft.validate();
    if (invalid != null) {
      setState(() => _error = invalid);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final controller = context.read<PromoController>();
    final ui = context.read<UiController>();
    final error = await controller.save(draft);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = error;
    });
    if (error == null) ui.showToast('Promociones guardadas. Ya se ven en la página de inicio.');
  }

  Future<void> _reset() async {
    final ok = await confirmAction(
      context,
      title: 'Restablecer valores',
      message: 'Se cargarán los precios, textos y colores originales en el formulario. '
          'No se aplican hasta que pulses Guardar.',
      confirmLabel: 'Restablecer',
    );
    if (!ok || !mounted) return;
    const d = PromoSettings.defaults;
    setState(() {
      _price.text = (d.monthlyPriceCents / 100).toStringAsFixed(2);
      _plusPrice.text = (d.plusPriceCents / 100).toStringAsFixed(2);
      _percent.text = '${d.firstMonthPercentOff}';
      _firstFree = d.firstFreeEnabled;
      for (final (e, c) in [(_free, d.freeCard), (_month, d.monthCard)]) {
        e.title.text = c.title;
        e.text.text = c.text;
        e.action.text = c.action;
        e.enabled = c.enabled;
        e.link = c.link;
        e.background = c.background;
        e.brand = c.brand;
        e.titleColor = c.titleColor;
        e.textColor = c.textColor;
      }
    });
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 12),
        child: Text(text, style: AppText.serif(size: 20, color: AppColors.wine)),
      );

  Widget _cardEditor(String name, _CardEditor e, String firstMonthPrice) {
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(name.toUpperCase(), style: AppText.kicker(color: AppColors.wine)),
        const SizedBox(height: 14),
        AdminSwitch(
          label: 'Mostrar en la página de inicio',
          value: e.enabled,
          onChanged: (v) => setState(() => e.enabled = v),
        ),
        AdminField(label: 'Título', controller: e.title, maxLines: 3, hint: 'Una línea por renglón'),
        AdminField(
          label: 'Texto',
          controller: e.text,
          maxLines: 2,
          hint: 'Usa {precio} para mostrar el precio del primer mes',
        ),
        AdminField(label: 'Texto del botón', controller: e.action),
        Text('AL PULSAR, LLEVA A', style: AppText.kicker(color: AppColors.wine)),
        const SizedBox(height: 7),
        DropdownButtonFormField<String>(
          initialValue: e.link,
          isExpanded: true,
          style: AppText.sans(size: 13, color: AppColors.wine),
          decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.zero)),
          items: [
            for (final entry in PromoCardConfig.links.entries) DropdownMenuItem(value: entry.key, child: Text(entry.value)),
          ],
          onChanged: (v) => setState(() => e.link = v ?? e.link),
        ),
        const SizedBox(height: 18),
        _ColorField(label: 'Color de fondo', value: e.background, onChanged: (v) => setState(() => e.background = v)),
        _ColorField(label: 'Color de "MOVEA"', value: e.brand, onChanged: (v) => setState(() => e.brand = v)),
        _ColorField(label: 'Color del título', value: e.titleColor, onChanged: (v) => setState(() => e.titleColor = v)),
        _ColorField(label: 'Color del texto y botón', value: e.textColor, onChanged: (v) => setState(() => e.textColor = v)),
        const SizedBox(height: 8),
        Text('VISTA PREVIA', style: AppText.kicker(color: AppColors.wine)),
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: PromoCard(config: e.build(), firstMonthPrice: firstMonthPrice),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cents = _priceCents;
    final pct = int.tryParse(_percent.text.trim());
    final firstMonth = (cents != null && pct != null && pct >= 0 && pct <= 100) ? cents * (100 - pct) ~/ 100 : null;
    final firstMonthLabel = firstMonth == null ? '—' : formatPrice(firstMonth);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
        'Lo que guardes aquí se aplica al instante en la página de inicio, el carrito y los planes. '
        'Los pagos siguen siendo simulados.',
        style: AppText.sans(size: 13, color: AppColors.mutedAlt, height: 1.6),
      ),
      _heading('Planes'),
      AdminField(
        label: 'Plan mensual ($currencySymbol)',
        controller: _price,
        hint: '29.90',
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      ),
      AdminField(
        label: 'Movea Plus: suscripción + prenda o accesorio ($currencySymbol)',
        controller: _plusPrice,
        hint: '59.90',
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      ),
      AdminField(
        label: 'Descuento del primer mes del plan mensual (%)',
        controller: _percent,
        hint: '50',
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      ),
      Text(
        'El primer mes del plan mensual costará $firstMonthLabel y luego ${cents == null ? '—' : formatPrice(cents)} al mes. '
        'Los alumnos que ya pagaron no cambian hasta que renueven.',
        style: AppText.sans(size: 12, color: AppColors.wine),
      ),
      _heading('Primera clase gratis'),
      AdminSwitch(
        label: 'Regalar el primer curso en la primera compra',
        help: 'Si lo apagas, la primera compra se cobra completa.',
        value: _firstFree,
        onChanged: (v) => setState(() => _firstFree = v),
      ),
      _heading('Tarjetas de la página de inicio'),
      _cardEditor('Tarjeta 1 · Primera clase gratis', _free, firstMonthLabel),
      _cardEditor('Tarjeta 2 · Primer mes con descuento', _month, firstMonthLabel),
      if (_error != null)
        Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(12),
          color: AppColors.errorBg,
          child: Text(_error!, style: AppText.sans(size: 12, color: AppColors.rose)),
        ),
      Row(children: [
        MoveaButton(label: 'Guardar promociones', loading: _saving, onPressed: _saving ? null : _save),
        const SizedBox(width: 18),
        TextLink(label: 'Restablecer valores', icon: null, onTap: _saving ? null : _reset),
      ]),
    ]);
  }
}

/// Color en formato #RRGGBB: muestras para elegir rápido y campo para escribirlo.
class _ColorField extends StatefulWidget {
  const _ColorField({required this.label, required this.value, required this.onChanged});
  final String label;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<_ColorField> createState() => _ColorFieldState();
}

class _ColorFieldState extends State<_ColorField> {
  late final TextEditingController _hex = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(_ColorField old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && _hex.text.toUpperCase() != widget.value.toUpperCase()) _hex.text = widget.value;
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final valid = PromoCardConfig.isHex(_hex.text);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.label.toUpperCase(), style: AppText.kicker(color: AppColors.wine)),
        const SizedBox(height: 7),
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final hex in _palette)
            Tooltip(
              message: hex,
              child: InkWell(
                onTap: () {
                  _hex.text = hex;
                  widget.onChanged(hex);
                },
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: PromoCardConfig.color(hex),
                    border: Border.all(
                      color: widget.value.toUpperCase() == hex ? AppColors.rose : AppColors.border,
                      width: widget.value.toUpperCase() == hex ? 3 : 1,
                    ),
                  ),
                ),
              ),
            ),
          SizedBox(
            width: 110,
            child: TextField(
              controller: _hex,
              maxLength: 7,
              style: AppText.sans(size: 13, color: valid ? AppColors.wine : AppColors.rose),
              decoration: const InputDecoration(
                isDense: true,
                counterText: '',
                hintText: '#RRGGBB',
                border: OutlineInputBorder(borderRadius: BorderRadius.zero),
              ),
              onChanged: (v) {
                setState(() {});
                widget.onChanged(v.startsWith('#') ? v : '#$v');
              },
            ),
          ),
        ]),
      ]),
    );
  }
}
