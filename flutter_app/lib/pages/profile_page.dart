import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/api.dart';
import '../state/auth_controller.dart';
import '../state/ui_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/states.dart';

/// Perfil: foto, nombre, correo, contraseña e historial de compras.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _name = TextEditingController();
  List<Purchase> _purchases = [];
  Map<String, String> _titles = {}; // id curso/paquete → título
  bool _loading = true;
  bool _savingName = false;
  bool _savingPhoto = false;

  @override
  void initState() {
    super.initState();
    _name.text = context.read<AuthController>().profile?.displayName ?? '';
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final (purchases, courses, packages) = await (Api.fetchPurchases(), Api.fetchCourses(), Api.fetchPackages()).wait;
    if (!mounted) return;
    setState(() {
      _purchases = purchases.data;
      _titles = {
        for (final c in courses.data) c.id: c.title,
        for (final p in packages.data) p.id: p.title,
      };
      _loading = false;
    });
  }

  void _toast(String msg) => context.read<UiController>().showToast(msg);

  Future<void> _saveName() async {
    final name = _name.text.trim();
    if (name.isEmpty) return _toast('El nombre no puede estar vacío');
    setState(() => _savingName = true);
    final err = await Api.updateProfile(displayName: name);
    if (!mounted) return;
    setState(() => _savingName = false);
    _toast(err ?? 'Nombre actualizado');
  }

  Future<void> _pickPhoto() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 400,
        maxHeight: 400,
        imageQuality: 80,
      );
      if (file == null) return;
      setState(() => _savingPhoto = true);
      final err = await Api.updateProfile(avatarBytes: await file.readAsBytes());
      if (!mounted) return;
      setState(() => _savingPhoto = false);
      _toast(err ?? 'Foto actualizada');
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingPhoto = false);
      _toast('No se pudo cargar la imagen');
    }
  }

  Future<void> _removePhoto() async {
    final err = await Api.updateProfile(removeAvatar: true);
    if (mounted) _toast(err ?? 'Foto eliminada');
  }

  Future<void> _openEmailDialog(String currentEmail) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => _ChangeEmailDialog(currentEmail: currentEmail));
    if (ok == true && mounted) {
      _toast(context.read<AuthController>().emailChangeRequiresVerification
          ? 'Revisa tu nuevo correo y confirma el cambio. Después vuelve a iniciar sesión.'
          : 'Correo actualizado');
    }
  }

  Future<void> _openPasswordDialog() async {
    final ok = await showDialog<bool>(context: context, builder: (_) => const _ChangePasswordDialog());
    if (ok == true && mounted) _toast('Contraseña actualizada');
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final profile = auth.profile;
    final mobile = Breakpoints.isMobile(context);
    if (profile == null) return const Spinner(label: 'Cargando perfil...');

    final card = _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  UserAvatar(url: profile.avatarUrl, name: profile.displayName, size: 84),
                  Positioned(
                    right: -4,
                    bottom: -4,
                    child: _savingPhoto
                        ? const SizedBox(
                            width: 30,
                            height: 30,
                            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.rose),
                          )
                        : CircleIconButton(
                            icon: LucideIcons.camera,
                            size: 32,
                            iconSize: 15,
                            background: AppColors.wine,
                            foreground: Colors.white,
                            tooltip: 'Cambiar foto',
                            onTap: _pickPhoto,
                          ),
                  ),
                ],
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(profile.displayName ?? 'Perfil', style: AppText.serif(size: 22, color: AppColors.wine)),
                  const SizedBox(height: 6),
                  _RoleChip(isAdmin: profile.isAdmin),
                  if (profile.avatarUrl != null) ...[
                    const SizedBox(height: 8),
                    Clickable(
                      onTap: _removePhoto,
                      child: Text('Quitar foto',
                          style: AppText.sans(size: 10, color: AppColors.mutedSoft).copyWith(
                            decoration: TextDecoration.underline,
                            decorationColor: AppColors.mutedSoft,
                          )),
                    ),
                  ],
                ]),
              ),
            ],
          ),
          const SizedBox(height: 26),
          const _Label('Nombre'),
          _Field(controller: _name, hint: 'Tu nombre'),
          const SizedBox(height: 12),
          MoveaButton(label: 'Guardar nombre', loading: _savingName, onPressed: _saveName, fullWidth: true),
        ],
      ),
    );

    final security = _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Acceso', style: AppText.serif(size: 20, color: AppColors.wine)),
          const SizedBox(height: 16),
          // Con Google no hay contraseña propia: correo y contraseña los gestiona Google.
          _SettingRow(
            icon: LucideIcons.mail,
            label: 'Correo',
            value: profile.email,
            action: auth.usesPasswordSignIn ? 'Cambiar' : null,
            onTap: auth.usesPasswordSignIn ? () => _openEmailDialog(profile.email) : null,
          ),
          const HairLine(),
          if (auth.usesPasswordSignIn)
            _SettingRow(
              icon: LucideIcons.lock,
              label: 'Contraseña',
              value: '••••••••',
              action: 'Cambiar',
              onTap: _openPasswordDialog,
            )
          else
            const _SettingRow(icon: LucideIcons.lock, label: 'Acceso', value: 'Cuenta de Google'),
          const HairLine(),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: TextLink(
              label: 'Cerrar sesión',
              icon: LucideIcons.logOut,
              onTap: () async {
                final router = GoRouter.of(context);
                await auth.signOut();
                router.go('/');
              },
            ),
          ),
        ],
      ),
    );

    final purchases = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(!Api.backend.instantCheckout && _purchases.isEmpty ? 'Tus inscripciones' : 'Historial de compras',
            style: AppText.display(30, color: AppColors.wine)),
        const SizedBox(height: 18),
        if (_loading)
          const Spinner()
        else if (_purchases.isNotEmpty)
          for (final p in _purchases) _PurchaseRow(purchase: p, titles: _titles)
        else if (!Api.backend.instantCheckout)
          EmptyState(
            title: 'Accesos gestionados por la escuela',
            message: 'Consulta tus cursos habilitados y solicitudes en Mis cursos. Los pagos se coordinan con administración.',
            action: MoveaButton(label: 'Mis cursos', onPressed: () => context.go('/my-courses')),
          )
        else
          EmptyState(
            title: 'Sin compras todavía',
            message: 'Cuando compres un curso o paquete aparecerá aquí.',
            action: MoveaButton(label: 'Ver catálogo', icon: LucideIcons.arrowRight, onPressed: () => context.go('/catalog')),
          ),
      ],
    );

    return SectionWrap(
      padding: const EdgeInsets.only(top: 50, bottom: 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Kicker('Mi cuenta'),
          const SizedBox(height: 20),
          EmTitle(const [('Mi\n', false), ('perfil.', true)], size: clampVw(context, 41, 5, 66)),
          const SizedBox(height: 44),
          if (mobile)
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              card,
              const SizedBox(height: 20),
              security,
              const SizedBox(height: 40),
              purchases,
            ])
          else
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 380,
                child: Column(children: [card, const SizedBox(height: 20), security]),
              ),
              const SizedBox(width: 50),
              Expanded(child: purchases),
            ]),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.border)),
        child: child,
      );
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({required this.isAdmin});
  final bool isAdmin;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: AppColors.cardRose, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(isAdmin ? LucideIcons.shield : LucideIcons.graduationCap, size: 13, color: AppColors.rose),
          const SizedBox(width: 6),
          Text(isAdmin ? 'Administración' : 'Alumna',
              style: AppText.sans(size: 10, color: AppColors.wine, weight: FontWeight.w600)),
        ]),
      );
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({required this.icon, required this.label, required this.value, this.action, this.onTap});
  final IconData icon;
  final String label;
  final String value;
  final String? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(children: [
          Icon(icon, size: 17, color: AppColors.rose),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label.toUpperCase(), style: AppText.kicker(color: AppColors.mutedSoft)),
              const SizedBox(height: 3),
              Text(value, overflow: TextOverflow.ellipsis, style: AppText.sans(size: 13, color: AppColors.wine)),
            ]),
          ),
          if (action != null && onTap != null) ...[
            const SizedBox(width: 10),
            HoverBuilder(
              onTap: onTap,
              builder: (context, hovered) => Text(
                action!,
                style: AppText.sans(size: 11, color: hovered ? AppColors.wine : AppColors.rose, weight: FontWeight.w600),
              ),
            ),
          ],
        ]),
      );
}

class _PurchaseRow extends StatelessWidget {
  const _PurchaseRow({required this.purchase, required this.titles});
  final Purchase purchase;
  final Map<String, String> titles;

  @override
  Widget build(BuildContext context) {
    final p = purchase;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const Icon(LucideIcons.shoppingBag, size: 18, color: AppColors.rose),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(formatDate(p.createdAt), style: AppText.serif(size: 16, color: AppColors.wine)),
                Text(
                  '${p.items.length} ${p.items.length == 1 ? 'artículo' : 'artículos'} · ${p.status == 'completed' ? 'Pago completado' : p.status}',
                  style: AppText.sans(size: 10, color: AppColors.mutedSoft),
                ),
              ]),
            ),
            Text(formatPrice(p.totalCents), style: AppText.serif(size: 18, color: AppColors.wine)),
          ]),
          const SizedBox(height: 10),
          for (final item in p.items)
            Padding(
              padding: const EdgeInsets.only(left: 32, top: 4),
              child: Row(children: [
                Icon(
                    item.itemType == 'package'
                        ? LucideIcons.package
                        : (item.itemType == 'product' ? LucideIcons.shirt : LucideIcons.playCircle),
                    size: 13,
                    color: AppColors.mutedSoft),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.itemType == 'product'
                        ? '${item.name ?? 'Producto'}'
                            '${item.variant != null && item.variant != Product.singleSize ? ' · Talla ${item.variant}' : ''}'
                            ' · x${item.quantity}'
                        : titles[item.courseId ?? item.packageId] ??
                            (item.itemType == 'package' ? 'Paquete eliminado' : 'Curso eliminado'),
                    style: AppText.sans(size: 12, color: AppColors.navLink),
                  ),
                ),
                Text(formatPrice(item.priceCents), style: AppText.sans(size: 11, color: AppColors.mutedSoft)),
              ]),
            ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text.toUpperCase(), style: AppText.kicker(color: AppColors.wine)),
      );
}

class _Field extends StatelessWidget {
  const _Field({required this.controller, this.hint, this.obscure = false, this.keyboardType});
  final TextEditingController controller;
  final String? hint;
  final bool obscure;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    const border = OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: AppColors.border));
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      style: AppText.sans(size: 13, color: AppColors.wine),
      decoration: InputDecoration(
        isDense: true,
        hintText: hint,
        hintStyle: AppText.sans(size: 13, color: const Color(0xFFB99AA8)),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: border,
        enabledBorder: border,
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: AppColors.rose),
        ),
      ),
    );
  }
}

/// Diálogo base con el estilo de la marca.
class _ProfileDialog extends StatelessWidget {
  const _ProfileDialog({required this.title, required this.children, this.error});
  final String title;
  final String? error;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: AppText.display(28, color: AppColors.wine)),
                const SizedBox(height: 18),
                if (error != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(12),
                    color: AppColors.errorBg,
                    child: Text(error!, style: AppText.sans(size: 12, color: AppColors.rose)),
                  ),
                ...children,
              ],
            ),
          ),
        ),
      );
}

class _ChangeEmailDialog extends StatefulWidget {
  const _ChangeEmailDialog({required this.currentEmail});
  final String currentEmail;

  @override
  State<_ChangeEmailDialog> createState() => _ChangeEmailDialogState();
}

class _ChangeEmailDialogState extends State<_ChangeEmailDialog> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final err = await Api.changeEmail(_email.text, _password.text);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _saving = false;
        _error = err;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => _ProfileDialog(
        title: 'Cambiar correo',
        error: _error,
        children: [
          Text('Correo actual: ${widget.currentEmail}', style: AppText.sans(size: 12, color: AppColors.mutedAlt)),
          const SizedBox(height: 16),
          const _Label('Nuevo correo'),
          _Field(controller: _email, hint: 'nuevo@correo.com', keyboardType: TextInputType.emailAddress),
          const SizedBox(height: 14),
          const _Label('Contraseña actual'),
          _Field(controller: _password, obscure: true),
          const SizedBox(height: 22),
          MoveaButton(label: 'Guardar', loading: _saving, fullWidth: true, onPressed: _submit),
          const SizedBox(height: 12),
          Center(child: TextLink(label: 'Cancelar', icon: null, onTap: () => Navigator.of(context).pop(false))),
        ],
      );
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_new.text != _confirm.text) {
      setState(() => _error = 'Las contraseñas nuevas no coinciden');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final err = await Api.changePassword(_current.text, _new.text);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _saving = false;
        _error = err;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => _ProfileDialog(
        title: 'Cambiar contraseña',
        error: _error,
        children: [
          const _Label('Contraseña actual'),
          _Field(controller: _current, obscure: true),
          const SizedBox(height: 14),
          const _Label('Nueva contraseña'),
          _Field(controller: _new, obscure: true, hint: 'Mínimo 6 caracteres'),
          const SizedBox(height: 14),
          const _Label('Repite la nueva contraseña'),
          _Field(controller: _confirm, obscure: true),
          const SizedBox(height: 22),
          MoveaButton(label: 'Guardar', loading: _saving, fullWidth: true, onPressed: _submit),
          const SizedBox(height: 12),
          Center(child: TextLink(label: 'Cancelar', icon: null, onTap: () => Navigator.of(context).pop(false))),
        ],
      );
}
