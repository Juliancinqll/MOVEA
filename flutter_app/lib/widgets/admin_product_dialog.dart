import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/models.dart';
import '../services/api.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import 'admin_forms.dart';
import 'common.dart';
import 'drive_upload_button.dart';

class _SizeRow {
  _SizeRow(String label, int stock)
      : label = TextEditingController(text: label),
        stock = TextEditingController(text: '$stock');
  final TextEditingController label;
  final TextEditingController stock;
  void dispose() {
    label.dispose();
    stock.dispose();
  }
}

/// Crear o editar un producto de la tienda: datos, fotos (Drive o enlace), tallas y stock.
class AdminProductDialog extends StatefulWidget {
  const AdminProductDialog({super.key, this.product});
  final Product? product;

  @override
  State<AdminProductDialog> createState() => _AdminProductDialogState();
}

class _AdminProductDialogState extends State<AdminProductDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _price;
  final _photoUrl = TextEditingController();
  late String _category;
  late bool _published;
  late bool _hasSizes;
  late List<String> _images;
  late List<_SizeRow> _rows;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _name = TextEditingController(text: p?.name ?? '');
    _description = TextEditingController(text: p?.description ?? '');
    _price = TextEditingController(text: p == null ? '' : centsToInput(p.priceCents));
    _category = p?.category ?? 'ropa';
    _published = p?.isPublished ?? true;
    _hasSizes = p?.sizes.isNotEmpty ?? true;
    _images = [...?p?.images];
    _rows = p == null || p.sizes.isEmpty
        ? [if (p != null) _SizeRow(Product.singleSize, p.stockOf(Product.singleSize))]
        : [for (final s in p.sizes) _SizeRow(s, p.stockOf(s))];
    if (p == null) _rows = [_SizeRow('S', 0), _SizeRow('M', 0), _SizeRow('L', 0)];
    if (!_hasSizes && _rows.isEmpty) _rows = [_SizeRow(Product.singleSize, 0)];
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    _photoUrl.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _toggleSizes(bool v) => setState(() {
        _hasSizes = v;
        if (!v) {
          final total = _rows.fold<int>(0, (s, r) => s + (int.tryParse(r.stock.text) ?? 0));
          for (final r in _rows) {
            r.dispose();
          }
          _rows = [_SizeRow(Product.singleSize, total)];
        } else {
          for (final r in _rows) {
            r.dispose();
          }
          _rows = [_SizeRow('S', 0), _SizeRow('M', 0), _SizeRow('L', 0)];
        }
      });

  void _addPhotoUrl() {
    final u = _photoUrl.text.trim();
    if (u.isEmpty) return;
    if (!(Uri.tryParse(u)?.hasScheme ?? false) || !u.startsWith('http')) {
      setState(() => _error = 'El enlace de la foto debe empezar por http:// o https://');
      return;
    }
    setState(() {
      _images.add(u);
      _photoUrl.clear();
      _error = null;
    });
  }

  Future<void> _save() async {
    final price = parsePriceToCents(_price.text);
    if (price == null) {
      setState(() => _error = 'Escribe un precio válido, por ejemplo 59.90');
      return;
    }
    final sizes = _hasSizes ? [for (final r in _rows) r.label.text.trim()] : <String>[];
    final stock = {
      for (final r in _rows)
        (_hasSizes ? r.label.text.trim() : Product.singleSize): int.tryParse(r.stock.text.trim()) ?? -1,
    };
    final product = Product(
      id: widget.product?.id ?? '',
      name: _name.text.trim(),
      description: _description.text.trim(),
      category: _category,
      priceCents: price,
      images: _images,
      sizes: sizes,
      stock: stock,
      isPublished: _published,
      sortOrder: widget.product?.sortOrder ?? 0,
    );
    final invalid = product.validate();
    if (invalid != null) {
      setState(() => _error = invalid);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final res = await Api.saveProduct(product);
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
  Widget build(BuildContext context) {
    return AdminDialog(
      title: widget.product == null ? 'Nuevo producto' : 'Editar producto',
      formKey: _formKey,
      maxWidth: 640,
      saving: _saving,
      error: _error,
      onSave: _save,
      children: [
        AdminField(label: 'Nombre', controller: _name, required: true, hint: 'Camiseta Móvea'),
        AdminField(label: 'Descripción', controller: _description, maxLines: 4, hint: 'Material, cuidados, medidas…'),
        Text('CATEGORÍA', style: AppText.kicker(color: AppColors.wine)),
        const SizedBox(height: 7),
        DropdownButtonFormField<String>(
          initialValue: _category,
          isExpanded: true,
          style: AppText.sans(size: 13, color: AppColors.wine),
          decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.zero)),
          items: [for (final e in Product.categories.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => setState(() => _category = v ?? _category),
        ),
        const SizedBox(height: 14),
        AdminField(
          label: 'Precio ($currencySymbol)',
          controller: _price,
          required: true,
          hint: '59.90',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        ),
        AdminSwitch(
          label: 'Publicado',
          help: 'Si lo apagas queda como borrador y no se ve en la tienda.',
          value: _published,
          onChanged: (v) => setState(() => _published = v),
        ),
        const SizedBox(height: 10),
        Text('FOTOS', style: AppText.kicker(color: AppColors.wine)),
        const SizedBox(height: 4),
        Text('La primera es la portada. Hasta 8.', style: AppText.sans(size: 11, color: AppColors.mutedSoft)),
        const SizedBox(height: 10),
        if (_images.isNotEmpty)
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (var i = 0; i < _images.length; i++)
              SizedBox(
                width: 96,
                child: Column(children: [
                  SizedBox(
                    width: 96,
                    height: 120,
                    child: Stack(fit: StackFit.expand, children: [
                      MoveaImage(_images[i], saturation: 1),
                      if (i == 0)
                        Positioned(
                          left: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            color: AppColors.wine,
                            child: Text('PORTADA', style: AppText.sans(size: 8, color: Colors.white, weight: FontWeight.w600)),
                          ),
                        ),
                    ]),
                  ),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    AdminIconAction(
                      icon: LucideIcons.arrowLeft,
                      tooltip: 'Mover antes',
                      onTap: i == 0
                          ? () {}
                          : () => setState(() {
                                final u = _images.removeAt(i);
                                _images.insert(i - 1, u);
                              }),
                    ),
                    AdminIconAction(
                      icon: LucideIcons.trash2,
                      tooltip: 'Quitar foto',
                      danger: true,
                      onTap: () => setState(() => _images.removeAt(i)),
                    ),
                  ]),
                ]),
              ),
          ]),
        const SizedBox(height: 10),
        if (_images.length < 8) ...[
          DriveUploadButton(image: true, onUploaded: (url) => setState(() => _images.add(url))),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: TextField(
                controller: _photoUrl,
                style: AppText.sans(size: 13, color: AppColors.wine),
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'O pega el enlace de una foto (https://…)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.zero),
                ),
                onSubmitted: (_) => _addPhotoUrl(),
              ),
            ),
            const SizedBox(width: 10),
            MoveaButton(label: 'Agregar', variant: MoveaButtonVariant.light, onPressed: _addPhotoUrl),
          ]),
        ],
        const SizedBox(height: 22),
        Text('TALLAS Y STOCK', style: AppText.kicker(color: AppColors.wine)),
        const SizedBox(height: 8),
        AdminSwitch(
          label: 'Tiene tallas',
          help: 'Apágalo para accesorios de talla única.',
          value: _hasSizes,
          onChanged: _toggleSizes,
        ),
        for (var i = 0; i < _rows.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              if (_hasSizes)
                SizedBox(
                  width: 110,
                  child: TextField(
                    controller: _rows[i].label,
                    style: AppText.sans(size: 13, color: AppColors.wine),
                    decoration: const InputDecoration(isDense: true, labelText: 'Talla', border: OutlineInputBorder(borderRadius: BorderRadius.zero)),
                  ),
                )
              else
                Text('Unidades', style: AppText.sans(size: 13, color: AppColors.wine)),
              const SizedBox(width: 12),
              SizedBox(
                width: 110,
                child: TextField(
                  controller: _rows[i].stock,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: AppText.sans(size: 13, color: AppColors.wine),
                  decoration: const InputDecoration(isDense: true, labelText: 'Stock', border: OutlineInputBorder(borderRadius: BorderRadius.zero)),
                ),
              ),
              if (_hasSizes && _rows.length > 1)
                AdminIconAction(
                  icon: LucideIcons.trash2,
                  tooltip: 'Quitar talla',
                  danger: true,
                  onTap: () => setState(() => _rows.removeAt(i).dispose()),
                ),
            ]),
          ),
        if (_hasSizes)
          Align(
            alignment: Alignment.centerLeft,
            child: TextLink(
              label: 'Agregar talla',
              icon: LucideIcons.plus,
              onTap: _rows.length >= 20 ? null : () => setState(() => _rows.add(_SizeRow('', 0))),
            ),
          ),
      ],
    );
  }
}
