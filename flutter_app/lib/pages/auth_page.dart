import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../state/auth_controller.dart';
import '../state/cart_controller.dart';
import '../state/promo_controller.dart';
import '../state/ui_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

enum _Mode { signin, signup, reset }

const _authImage =
    'https://images.pexels.com/photos/6926734/pexels-photo-6926734.jpeg?auto=compress&cs=tinysrgb&h=650&w=940';

/// Equivalente a src/pages/AuthPage.tsx
class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  _Mode _mode = _Mode.signin;
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _showPwd = false;
  String? _error;
  String? _success;
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  void _setMode(_Mode m) => setState(() {
        _mode = m;
        _error = null;
        _success = null;
      });

  Future<void> _submit() async {
    if (_loading) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final auth = context.read<AuthController>();
    final router = GoRouter.of(context);
    final email = _email.text.trim();
    final password = _password.text;

    setState(() {
      _error = null;
      _success = null;
      _loading = true;
    });

    switch (_mode) {
      case _Mode.reset:
        final resetErr = await auth.resetPassword(email);
        if (!mounted) return;
        setState(() {
          _loading = false;
          if (resetErr != null) {
            _error = resetErr;
          } else {
            _success = 'Si existe una cuenta con ese correo, recibirás un enlace para recuperar tu contraseña. Revisa también spam.';
          }
        });
      case _Mode.signup:
        if (password.length < 6) {
          setState(() {
            _error = 'La contraseña debe tener al menos 6 caracteres.';
            _loading = false;
          });
          return;
        }
        final name = _name.text.trim().isEmpty ? email.split('@').first : _name.text.trim();
        final signUpErr = await auth.signUp(email, password, name);
        if (!mounted) return;
        setState(() => _loading = false);
        if (signUpErr != null) {
          setState(() => _error = _translateError(signUpErr));
          return;
        }
        _afterLogin(router, newAccount: true);
      case _Mode.signin:
        final signInErr = await auth.signIn(email, password);
        if (!mounted) return;
        setState(() => _loading = false);
        if (signInErr != null) {
          setState(() => _error = _translateError(signInErr));
          return;
        }
        _afterLogin(router, newAccount: false);
    }
  }

  /// Tras entrar: si venía con el carrito lleno vuelve a pagar (la promoción se asigna sola ahí);
  /// una cuenta nueva recibe la bienvenida con la promoción de primera clase.
  void _afterLogin(GoRouter router, {required bool newAccount}) {
    final hasCart = context.read<CartController>().items.isNotEmpty;
    if (newAccount && context.read<PromoController>().settings.firstFreeEnabled) {
      context.read<UiController>().showToast(
            '¡Bienvenida a MOVEA! Tu primer curso va gratis: se aplica solo al pagar.',
            duration: const Duration(seconds: 5),
          );
    }
    router.go(hasCart ? '/cart' : (newAccount ? '/catalog' : '/'));
  }

  Future<void> _google() async {
    if (_loading) return;
    final auth = context.read<AuthController>();
    final router = GoRouter.of(context);
    final signup = _mode == _Mode.signup;
    setState(() {
      _error = null;
      _success = null;
      _loading = true;
    });
    final err = await auth.signInWithGoogle();
    if (!mounted) return;
    setState(() => _loading = false);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    // Si cerró la ventana de Google no hay sesión: se queda en esta pantalla.
    if (auth.isLoggedIn) _afterLogin(router, newAccount: signup);
  }

  void _fillDemo(bool admin) {
    setState(() {
      _email.text = admin ? 'admin@movea.dance' : 'alumno@movea.dance';
      _password.text = admin ? 'admin123' : 'alumno123';
      _mode = _Mode.signin;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);

    final kicker = switch (_mode) {
      _Mode.signin => 'Bienvenida de vuelta',
      _Mode.signup => 'Crea tu cuenta',
      _Mode.reset => 'Recuperar acceso',
    };
    final title = switch (_mode) {
      _Mode.signin => 'Iniciar sesión',
      _Mode.signup => 'Regístrate',
      _Mode.reset => 'Recuperar contraseña',
    };
    final submitLabel = switch (_mode) {
      _Mode.signin => 'Iniciar sesión',
      _Mode.signup => 'Crear cuenta',
      _Mode.reset => 'Enviar correo',
    };

    final form = Padding(
      padding: EdgeInsets.symmetric(horizontal: mobile ? 24 : 48, vertical: mobile ? 36 : 52),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Kicker(kicker),
            const SizedBox(height: 16),
            Text(title, style: AppText.display(mobile ? 36 : 44, color: AppColors.heading, height: 1.05)),
            const SizedBox(height: 26),
            if (_error != null) _Notice(text: _error!, success: false),
            if (_success != null) _Notice(text: _success!, success: true),
            if (_mode == _Mode.signup) ...[
              _InputGroup(icon: LucideIcons.user, hint: 'Nombre', controller: _name, required: true),
              const SizedBox(height: 12),
            ],
            _InputGroup(
              icon: LucideIcons.mail,
              hint: 'Correo electrónico',
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              required: true,
              validator: (v) => (v ?? '').contains('@') ? null : 'Introduce un correo válido',
              onSubmitted: _mode == _Mode.reset ? (_) => _submit() : null,
            ),
            if (_mode != _Mode.reset) ...[
              const SizedBox(height: 12),
              _InputGroup(
                icon: LucideIcons.lock,
                hint: 'Contraseña',
                controller: _password,
                obscure: !_showPwd,
                required: true,
                onSubmitted: (_) => _submit(),
                trailing: Clickable(
                  onTap: () => setState(() => _showPwd = !_showPwd),
                  child: Icon(_showPwd ? LucideIcons.eyeOff : LucideIcons.eye, size: 16, color: AppColors.mutedSoft),
                ),
              ),
            ],
            const SizedBox(height: 22),
            MoveaButton(
              label: submitLabel,
              icon: LucideIcons.arrowRight,
              fullWidth: true,
              loading: _loading,
              onPressed: _submit,
            ),
            if (_mode != _Mode.reset && context.watch<AuthController>().supportsGoogleSignIn) ...[
              const SizedBox(height: 18),
              const _OrDivider(),
              const SizedBox(height: 18),
              _GoogleButton(
                label: _mode == _Mode.signup ? 'Registrarme con Google' : 'Continuar con Google',
                loading: _loading,
                onTap: _google,
              ),
            ],
            const SizedBox(height: 22),
            Align(
              alignment: Alignment.centerLeft,
              child: _mode == _Mode.signin
                  ? TextLink(label: '¿Olvidaste tu contraseña?', icon: null, onTap: () => _setMode(_Mode.reset))
                  : TextLink(label: 'Volver a iniciar sesión', icon: null, onTap: () => _setMode(_Mode.signin)),
            ),
            if (_mode != _Mode.reset) ...[
              const SizedBox(height: 18),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    _mode == _Mode.signin ? '¿No tienes cuenta? ' : '¿Ya tienes cuenta? ',
                    style: AppText.sans(size: 12, color: AppColors.mutedAlt),
                  ),
                  HoverBuilder(
                    onTap: () => _setMode(_mode == _Mode.signin ? _Mode.signup : _Mode.signin),
                    builder: (context, hovered) => Text(
                      _mode == _Mode.signin ? 'Regístrate' : 'Inicia sesión',
                      style: AppText.sans(
                        size: 12,
                        color: hovered ? AppColors.wine : AppColors.rose,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (context.watch<AuthController>().supportsDemoAccounts) ...[
              const SizedBox(height: 30),
              // .demo-accounts
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8EEF1),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Icon(LucideIcons.info, size: 14, color: AppColors.rose),
                      const SizedBox(width: 8),
                      Text('CUENTAS DE PRUEBA', style: AppText.kicker()),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: _DemoButton(icon: LucideIcons.graduationCap, label: 'Alumna', onTap: () => _fillDemo(false))),
                      const SizedBox(width: 10),
                      Expanded(child: _DemoButton(icon: LucideIcons.shield, label: 'Admin', onTap: () => _fillDemo(true))),
                    ]),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );

    // La imagen y el degradado rellenan; el texto define la altura mínima.
    final visual = Stack(
      children: [
        const Positioned.fill(child: MoveaImage(_authImage, saturation: 0.7)),
        const Positioned.fill(
          child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.2, 1],
              colors: [Color(0x1A55152F), Color(0xE63C0E2E)],
            ),
          ),
        ),
        ),
        Container(
          constraints: const BoxConstraints(minHeight: 220),
          alignment: Alignment.bottomLeft,
          padding: EdgeInsets.all(mobile ? 26 : 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EmTitle(
                const [('Baila, conecta,\n', false), ('vive.', true)],
                size: mobile ? 36 : 48,
                color: Colors.white,
                emColor: AppColors.pinkEm,
              ),
              const SizedBox(height: 14),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Text(
                  'Únete a Movea y accede a cientos de clases de baile desde donde estés.',
                  style: AppText.sans(size: 13, color: const Color(0xFFDCB8C7), height: 1.6),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return SectionWrap(
      padding: EdgeInsets.symmetric(vertical: mobile ? 40 : 70),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Container(
            decoration: const BoxDecoration(
              color: AppColors.surface,
              boxShadow: [BoxShadow(color: AppColors.softShadow, blurRadius: 50, offset: Offset(0, 22))],
            ),
            child: mobile
                ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [visual, form])
                : Builder(builder: (context) {
                    // Imagen a la izquierda (10/21 del ancho) con la misma altura que el formulario.
                    // El ancho se calcula sin LayoutBuilder: reconstruir campos de texto dentro de
                    // un LayoutBuilder provoca errores de layout al escribir.
                    final cardWidth = math.min(1000.0, SectionWrap.widthOf(context));
                    final visualWidth = cardWidth * 10 / 21;
                    return ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 560),
                      child: Stack(
                        children: [
                          Positioned(left: 0, top: 0, bottom: 0, width: visualWidth, child: visual),
                          Padding(padding: EdgeInsets.only(left: visualWidth), child: form),
                        ],
                      ),
                    );
                  }),
          ),
        ),
      ),
    );
  }
}

String _translateError(String msg) {
  if (msg.contains('Invalid login credentials')) return 'Correo o contraseña incorrectos.';
  if (msg.contains('already registered')) return 'Ya existe una cuenta con este correo.';
  if (msg.contains('Password should be')) return 'La contraseña debe tener al menos 6 caracteres.';
  return msg;
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.success});
  final String text;
  final bool success;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: success ? AppColors.successBg : AppColors.errorBg,
          border: Border(left: BorderSide(color: success ? AppColors.success : AppColors.rose, width: 3)),
        ),
        child: Text(text, style: AppText.sans(size: 12, color: success ? AppColors.success : AppColors.rose, height: 1.5)),
      );
}

class _InputGroup extends StatelessWidget {
  const _InputGroup({
    required this.icon,
    required this.hint,
    required this.controller,
    this.obscure = false,
    this.required = false,
    this.keyboardType,
    this.trailing,
    this.validator,
    this.onSubmitted,
  });

  final IconData icon;
  final String hint;
  final TextEditingController controller;
  final bool obscure;
  final bool required;
  final TextInputType? keyboardType;
  final Widget? trailing;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c) =>
        OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: c));
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      onFieldSubmitted: onSubmitted,
      style: AppText.sans(size: 13, color: AppColors.wine),
      validator: (v) {
        if (required && (v == null || v.trim().isEmpty)) return 'Este campo es obligatorio';
        return validator?.call(v);
      },
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppText.sans(size: 13, color: const Color(0xFFB99AA8)),
        prefixIcon: Icon(icon, size: 17, color: AppColors.rose),
        suffixIcon: trailing == null ? null : Padding(padding: const EdgeInsets.only(right: 12), child: trailing),
        suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        border: border(AppColors.border),
        enabledBorder: border(AppColors.border),
        focusedBorder: border(AppColors.rose),
        errorBorder: border(AppColors.rose),
        focusedErrorBorder: border(AppColors.rose),
        errorStyle: AppText.sans(size: 10, color: AppColors.rose),
      ),
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) => Row(children: [
        const Expanded(child: HairLine()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text('O', style: AppText.sans(size: 10, color: AppColors.mutedSoft, letterSpacingEm: 0.12)),
        ),
        const Expanded(child: HairLine()),
      ]);
}

/// Botón "Continuar con Google" con el estilo de la página (borde fino, fondo blanco).
class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.label, required this.onTap, this.loading = false});
  final String label;
  final VoidCallback onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) => HoverBuilder(
        onTap: loading ? null : onTap,
        builder: (context, hovered) => AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 49),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: hovered && !loading ? AppColors.rose : AppColors.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Lucide no incluye iconos de marca: "G" con el rosa de la paleta (como los iconos del formulario).
              Text('G', style: AppText.sans(size: 17, color: AppColors.rose, weight: FontWeight.w700)),
              const SizedBox(width: 12),
              Text(loading ? 'Procesando...' : label, style: AppText.sans(size: 11, color: AppColors.wine, weight: FontWeight.w500)),
            ],
          ),
        ),
      );
}

class _DemoButton extends StatelessWidget {
  const _DemoButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => HoverBuilder(
        onTap: onTap,
        builder: (context, hovered) => AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: hovered ? AppColors.wine : Colors.white,
            border: Border.all(color: hovered ? AppColors.wine : AppColors.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: hovered ? Colors.white : AppColors.wine),
              const SizedBox(width: 8),
              Text(label, style: AppText.sans(size: 11, color: hovered ? Colors.white : AppColors.wine)),
            ],
          ),
        ),
      );
}
