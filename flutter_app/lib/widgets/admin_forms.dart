import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_theme.dart';
import 'common.dart';

/// Diálogo de formulario del panel de administración.
class AdminDialog extends StatelessWidget {
  const AdminDialog({
    super.key,
    required this.title,
    required this.formKey,
    required this.children,
    required this.onSave,
    this.saving = false,
    this.error,
    this.maxWidth = 520,
  });

  final String title;
  final GlobalKey<FormState> formKey;
  final List<Widget> children;
  final VoidCallback onSave;
  final bool saving;
  final String? error;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Form(
          key: formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(child: Text(title, style: AppText.display(28, color: AppColors.wine))),
                  Clickable(
                    onTap: () => Navigator.of(context).pop(),
                    child: const Icon(LucideIcons.x, size: 20, color: AppColors.wine),
                  ),
                ]),
                const SizedBox(height: 20),
                if (error != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(12),
                    color: AppColors.errorBg,
                    child: Text(error!, style: AppText.sans(size: 12, color: AppColors.rose)),
                  ),
                ...children,
                const SizedBox(height: 24),
                MoveaButton(label: 'Guardar', icon: LucideIcons.check, loading: saving, fullWidth: true, onPressed: onSave),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Campo de texto con etiqueta y validación.
class AdminField extends StatelessWidget {
  const AdminField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.required = false,
    this.maxLines = 1,
    this.keyboardType,
    this.validator,
    this.inputFormatters,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final bool required;
  final int maxLines;
  final TextInputType? keyboardType;
  final String? Function(String value)? validator;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c) =>
        OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: c));
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${label.toUpperCase()}${required ? ' *' : ''}', style: AppText.kicker(color: AppColors.wine)),
          const SizedBox(height: 7),
          TextFormField(
            controller: controller,
            maxLines: maxLines,
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
            style: AppText.sans(size: 13, color: AppColors.wine),
            validator: (v) {
              final value = (v ?? '').trim();
              if (required && value.isEmpty) return 'Campo obligatorio';
              return validator?.call(value);
            },
            decoration: InputDecoration(
              isDense: true,
              hintText: hint,
              hintStyle: AppText.sans(size: 13, color: const Color(0xFFB99AA8)),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              border: border(AppColors.border),
              enabledBorder: border(AppColors.border),
              focusedBorder: border(AppColors.rose),
              errorBorder: border(AppColors.rose),
              focusedErrorBorder: border(AppColors.rose),
              errorStyle: AppText.sans(size: 10, color: AppColors.rose),
            ),
          ),
        ],
      ),
    );
  }
}

/// Interruptor con etiqueta.
class AdminSwitch extends StatelessWidget {
  const AdminSwitch({super.key, required this.label, required this.value, required this.onChanged, this.help});
  final String label;
  final String? help;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: AppText.sans(size: 13, color: AppColors.wine, weight: FontWeight.w500)),
              if (help != null) Text(help!, style: AppText.sans(size: 10, color: AppColors.mutedSoft)),
            ]),
          ),
          Switch(value: value, onChanged: onChanged, activeTrackColor: AppColors.rose),
        ]),
      );
}

/// Pide confirmación antes de borrar. Devuelve true si se confirma.
Future<bool> confirmDelete(BuildContext context, {required String title, required String message}) =>
    confirmAction(context, title: title, message: message, confirmLabel: 'Eliminar', icon: LucideIcons.trash2);

/// Diálogo de confirmación con el estilo de la marca. Devuelve true si se confirma.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirmar',
  IconData icon = LucideIcons.checkCircle2,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(icon, size: 28, color: AppColors.rose),
              const SizedBox(height: 14),
              Text(title, style: AppText.display(24, color: AppColors.wine)),
              const SizedBox(height: 10),
              Text(message, style: AppText.sans(size: 13, color: AppColors.mutedAlt, height: 1.6)),
              const SizedBox(height: 24),
              MoveaButton(label: confirmLabel, fullWidth: true, onPressed: () => Navigator.of(context).pop(true)),
              const SizedBox(height: 12),
              Center(child: TextLink(label: 'Cancelar', icon: null, onTap: () => Navigator.of(context).pop(false))),
            ],
          ),
        ),
      ),
    ),
  );
  return ok == true;
}

/// "19.90" o "19,90" → 1990 céntimos. Devuelve null si no es válido.
int? parsePriceToCents(String text) {
  final v = double.tryParse(text.trim().replaceAll(',', '.'));
  if (v == null || v < 0) return null;
  return (v * 100).round();
}

String centsToInput(int cents) => (cents / 100).toStringAsFixed(2);

/// "7:30" → 450 s; "7" → 420 s. Devuelve null si no es válido.
int? parseDuration(String text) {
  final t = text.trim();
  if (t.contains(':')) {
    final parts = t.split(':');
    final m = int.tryParse(parts[0]);
    final s = int.tryParse(parts.length > 1 ? parts[1] : '0');
    if (m == null || s == null || s >= 60) return null;
    return m * 60 + s;
  }
  final m = int.tryParse(t);
  return m == null ? null : m * 60;
}

String durationToInput(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

/// Botón pequeño de acción (editar / eliminar) para filas de admin.
class AdminIconAction extends StatelessWidget {
  const AdminIconAction({super.key, required this.icon, required this.tooltip, required this.onTap, this.danger = false});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) => MoveaTooltip(
        message: tooltip,
        child: HoverBuilder(
          onTap: onTap,
          builder: (context, hovered) => Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: hovered ? (danger ? AppColors.errorBg : AppColors.cardRose) : Colors.transparent,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 15, color: danger ? AppColors.rose : AppColors.wine),
          ),
        ),
      );
}

/// Valida una URL opcional (vacía o http/https).
String? validUrl(String v) =>
    v.isEmpty || v.startsWith('http://') || v.startsWith('https://') ? null : 'Debe empezar por http:// o https://';
