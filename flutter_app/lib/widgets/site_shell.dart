import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../state/auth_controller.dart';
import '../state/cart_controller.dart';
import '../state/ui_controller.dart';
import '../theme/app_theme.dart';
import 'cart_drawer.dart';
import 'common.dart';

const _logoAsset = 'assets/images/logo.svg';

/// Permite a las páginas hacer scroll suave a una sección (`scrollIntoView`).
class ShellScroll extends InheritedWidget {
  const ShellScroll({super.key, required this.controller, required super.child});
  final ScrollController controller;

  static ScrollController? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellScroll>()?.controller;

  @override
  bool updateShouldNotify(ShellScroll oldWidget) => controller != oldWidget.controller;
}

void scrollToSection(GlobalKey key) {
  final ctx = key.currentContext;
  if (ctx != null) {
    Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 600), curve: Curves.easeInOut);
  }
}

/// Logo horizontal de Movea (SVG vectorial, ratio ~2.4:1): se ve nítido a cualquier tamaño.
class MoveaLogo extends StatelessWidget {
  const MoveaLogo({super.key, this.width = 150});
  final double width;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
        _logoAsset,
        width: width,
        fit: BoxFit.contain,
        semanticsLabel: 'Movea — baila, conecta, vive',
      );
}

/// El navbar completo necesita más ancho que el breakpoint de 780px
/// cuando hay sesión de admin; por debajo de este ancho se usa el menú hamburguesa.
bool _compactNav(BuildContext context) {
  final auth = context.read<AuthController>();
  final width = MediaQuery.sizeOf(context).width;
  // Con sesión el menú tiene más enlaces ("Mis cursos", "Administración"): se pasa antes al menú hamburguesa.
  return width <= (auth.isAdmin ? 1400 : auth.profile != null ? 1280 : 1100);
}

/// Ancho que necesita el navbar de escritorio con todos sus enlaces.
double _navNeededWidth(AuthController auth) => auth.isAdmin ? 1340 : (auth.profile != null ? 1240 : 1180);

/// Shell común a todas las rutas: Header + página + Footer, carrito y toast.
class SiteShell extends StatefulWidget {
  const SiteShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  State<SiteShell> createState() => _SiteShellState();
}

class _SiteShellState extends State<SiteShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _scroll = ScrollController();
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();

  bool _menuOpen = false;
  bool _userMenuOpen = false;
  bool _searchOpen = false;

  @override
  void initState() {
    super.initState();
    context.read<UiController>().openCartHandler = () => _scaffoldKey.currentState?.openEndDrawer();
  }

  @override
  void didUpdateWidget(covariant SiteShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location != widget.location) {
      // Igual que el router web: al cambiar de ruta vuelve arriba.
      if (_scroll.hasClients) _scroll.jumpTo(0);
      _menuOpen = false;
      _userMenuOpen = false;
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _go(String to) {
    setState(() {
      _menuOpen = false;
      _userMenuOpen = false;
    });
    context.go(to);
  }

  void _submitSearch() {
    final q = _searchCtrl.text.trim();
    setState(() => _searchOpen = false);
    _searchCtrl.clear();
    context.go(q.isEmpty ? '/catalog' : '/catalog?q=${Uri.encodeQueryComponent(q)}');
  }

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final headerHeight = 28.0 + (mobile ? 70 : 80);

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      drawerScrimColor: AppColors.backdrop,
      endDrawer: const CartDrawer(),
      body: Stack(
        children: [
          ShellScroll(
            controller: _scroll,
            child: SingleChildScrollView(
              controller: _scroll,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _Topline(),
                  _Navbar(
                    location: widget.location,
                    menuOpen: _menuOpen,
                    onGo: _go,
                    onToggleSearch: () {
                      setState(() => _searchOpen = !_searchOpen);
                      if (_searchOpen) _searchFocus.requestFocus();
                    },
                    onOpenCart: () => _scaffoldKey.currentState?.openEndDrawer(),
                    onToggleUserMenu: () => setState(() => _userMenuOpen = !_userMenuOpen),
                    onToggleMenu: () => setState(() => _menuOpen = !_menuOpen),
                  ),
                  widget.child,
                  _Footer(onGo: _go),
                ],
              ),
            ),
          ),

          // Overlays anclados al header (se desplazan con el scroll, como `position: absolute`).
          if (_userMenuOpen)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _userMenuOpen = false),
              ),
            ),
          AnimatedBuilder(
            animation: _scroll,
            builder: (context, _) {
              final offset = _scroll.hasClients ? _scroll.offset : 0.0;
              final pad = pagePadding(context);
              return Stack(
                children: [
                  if (_searchOpen)
                    Positioned(
                      top: headerHeight - offset,
                      left: pad,
                      right: pad,
                      child: _SearchPanel(
                        controller: _searchCtrl,
                        focusNode: _searchFocus,
                        onSubmit: _submitSearch,
                        onClose: () => setState(() => _searchOpen = false),
                      ),
                    ),
                  if (_menuOpen && _compactNav(context))
                    Positioned(
                      top: headerHeight - offset - 10,
                      left: MediaQuery.sizeOf(context).width * 0.05,
                      right: MediaQuery.sizeOf(context).width * 0.05,
                      child: _MobileMenu(location: widget.location, onGo: _go),
                    ),
                  if (_userMenuOpen)
                    Positioned(
                      top: headerHeight - offset - 12,
                      right: pad,
                      child: _UserDropdown(
                        onGo: _go,
                        onSignOut: () async {
                          setState(() => _userMenuOpen = false);
                          final router = GoRouter.of(context);
                            final ui = context.read<UiController>();
                            try {
                              await context.read<AuthController>().signOut();
                              if (mounted) router.go('/');
                            } catch (_) {
                              if (mounted) ui.showToast('No se pudo cerrar sesión. Inténtalo de nuevo.');
                            }
                        },
                      ),
                    ),
                ],
              );
            },
          ),
          const _ToastLayer(),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Topline
// ---------------------------------------------------------------------------

class _Topline extends StatelessWidget {
  const _Topline();

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final style = AppText.sans(size: 9, color: AppColors.toplineText, letterSpacingEm: 0.21);
    return Container(
      constraints: const BoxConstraints(minHeight: 28),
      padding: EdgeInsets.symmetric(horizontal: pagePadding(context), vertical: 7),
      color: AppColors.wine,
      child: Row(
        mainAxisAlignment: mobile ? MainAxisAlignment.center : MainAxisAlignment.spaceBetween,
        children: [
          Text('BAILA · CONECTA · VIVE', style: style),
          if (!mobile)
            Opacity(opacity: 0.75, child: Text('ESCUELA ONLINE DE DANZA CONSCIENTE', style: style)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Navbar
// ---------------------------------------------------------------------------

bool _isActive(String location, String name) {
  final path = Uri.parse(location).path;
  if (name == 'home') return path == '/' || path.isEmpty;
  return path.startsWith('/$name');
}

class _Navbar extends StatelessWidget {
  const _Navbar({
    required this.location,
    required this.menuOpen,
    required this.onGo,
    required this.onToggleSearch,
    required this.onOpenCart,
    required this.onToggleUserMenu,
    required this.onToggleMenu,
  });

  final String location;
  final bool menuOpen;
  final void Function(String) onGo;
  final VoidCallback onToggleSearch;
  final VoidCallback onOpenCart;
  final VoidCallback onToggleUserMenu;
  final VoidCallback onToggleMenu;

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final small = Breakpoints.isSmall(context);
    final compact = _compactNav(context);
    final auth = context.watch<AuthController>();
    final cart = context.watch<CartController>();
    final profile = auth.profile;

    return Container(
      height: mobile ? 70 : 80,
      // Alineado con el contenido (1180 px); si los enlaces no caben, usa algo más de ancho.
      padding: EdgeInsets.symmetric(
        horizontal: math.min(
          pagePadding(context),
          math.max(24.0, (MediaQuery.sizeOf(context).width - _navNeededWidth(auth)) / 2),
        ),
      ),
      color: AppColors.background,
      child: Row(
        children: [
          Clickable(
            onTap: () => onGo('/'),
            child: SizedBox(
              width: mobile ? 124 : 156,
              height: mobile ? 62 : 72,
              child: Align(alignment: Alignment.centerLeft, child: MoveaLogo(width: mobile ? 124 : 156)),
            ),
          ),
          const Spacer(),
          if (!compact) ...[
            _NavLink('Inicio', active: _isActive(location, 'home'), onTap: () => onGo('/')),
            const SizedBox(width: 26),
            _NavLink('Cursos', active: _isActive(location, 'catalog'), onTap: () => onGo('/catalog')),
            const SizedBox(width: 26),
            _NavLink('Ropa y accesorios', active: _isActive(location, 'shop'), onTap: () => onGo('/shop')),
            const SizedBox(width: 26),
            _NavLink('Planes', active: _isActive(location, 'subscription'), onTap: () => onGo('/subscription')),
            if (profile != null) ...[
              const SizedBox(width: 26),
              _NavLink('Mis cursos', active: _isActive(location, 'my-courses'), onTap: () => onGo('/my-courses')),
            ],
            if (auth.isAdmin) ...[
              const SizedBox(width: 26),
              _NavLink('Administración', active: _isActive(location, 'admin'), onTap: () => onGo('/admin')),
            ],
            const SizedBox(width: 26),
            _NavCta(
              label: profile == null ? 'Ingresar' : 'Mi perfil',
              onTap: () => onGo(profile == null ? '/auth' : '/profile'),
            ),
            const SizedBox(width: 26),
          ],
          // .header-tools
          _ToolButton(icon: LucideIcons.search, tooltip: 'Buscar', onTap: onToggleSearch),
          SizedBox(width: small ? 10 : 15),
          _ToolButton(
            icon: LucideIcons.shoppingBag,
            size: 19,
            tooltip: 'Abrir carrito',
            onTap: onOpenCart,
            badge: cart.count > 0 ? '${cart.count}' : null,
          ),
          SizedBox(width: small ? 10 : 15),
          if (profile != null)
            Clickable(
              onTap: onToggleUserMenu,
              child: UserAvatar(url: profile.avatarUrl, name: profile.displayName),
            )
          else
            _ToolButton(icon: LucideIcons.user, tooltip: 'Iniciar sesión', onTap: () => onGo('/auth')),
          if (compact) ...[
            SizedBox(width: small ? 10 : 15),
            _ToolButton(icon: menuOpen ? LucideIcons.x : LucideIcons.menu, size: 24, tooltip: 'Abrir menú', onTap: onToggleMenu),
          ],
        ],
      ),
    );
  }
}

class _NavLink extends StatelessWidget {
  const _NavLink(this.label, {required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => HoverBuilder(
        onTap: onTap,
        builder: (context, hovered) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 250),
              style: AppText.sans(
                size: 12,
                color: hovered || active ? AppColors.rose : AppColors.navLink,
                weight: active ? FontWeight.w600 : FontWeight.w400,
              ),
              child: Text(label),
            ),
            const SizedBox(height: 4),
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: active ? 16 : 0,
              height: 1,
              color: AppColors.rose,
            ),
          ],
        ),
      );
}

class _NavCta extends StatelessWidget {
  const _NavCta({required this.label, required this.onTap, this.expand = false});
  final String label;
  final VoidCallback onTap;
  final bool expand;

  @override
  Widget build(BuildContext context) => HoverBuilder(
        onTap: onTap,
        builder: (context, hovered) => AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          decoration: BoxDecoration(
            color: hovered ? AppColors.rose : AppColors.wine,
            borderRadius: BorderRadius.circular(3),
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label, style: AppText.sans(size: 12, color: Colors.white)),
              const SizedBox(width: 10),
              const Icon(LucideIcons.arrowRight, size: 15, color: Colors.white),
            ],
          ),
        ),
      );
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({required this.icon, required this.onTap, this.tooltip, this.size = 18, this.badge});
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final double size;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final btn = HoverBuilder(
      onTap: onTap,
      builder: (context, hovered) => Padding(
        padding: const EdgeInsets.all(4),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(icon, size: size, color: hovered ? AppColors.rose : AppColors.wine),
            if (badge != null)
              Positioned(
                top: -9,
                right: -8,
                child: Container(
                  width: 15,
                  height: 15,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: AppColors.rose, shape: BoxShape.circle),
                  child: Text(badge!, style: AppText.sans(size: 8, color: Colors.white, weight: FontWeight.w700)),
                ),
              ),
          ],
        ),
      ),
    );
    return tooltip == null ? btn : Tooltip(message: tooltip!, child: btn);
  }
}

// ---------------------------------------------------------------------------
// Overlays
// ---------------------------------------------------------------------------

class _SearchPanel extends StatelessWidget {
  const _SearchPanel({required this.controller, required this.focusNode, required this.onSubmit, required this.onClose});
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSubmit;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surface,
        elevation: 0,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            boxShadow: [BoxShadow(color: AppColors.softShadow, blurRadius: 30, offset: Offset(0, 14))],
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 670),
              child: Row(
                children: [
                  const Icon(LucideIcons.search, size: 17, color: AppColors.rose),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      autofocus: true,
                      onSubmitted: (_) => onSubmit(),
                      textInputAction: TextInputAction.search,
                      style: AppText.sans(size: 14, color: AppColors.wine),
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: 'Busca un curso, estilo o instructor',
                        hintStyle: AppText.sans(size: 14, color: const Color(0xFFB99AA8)),
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                    ),
                  ),
                  Clickable(onTap: onClose, child: const Icon(LucideIcons.x, size: 17, color: AppColors.wine)),
                ],
              ),
            ),
          ),
        ),
      );
}

class _MobileMenu extends StatelessWidget {
  const _MobileMenu({required this.location, required this.onGo});
  final String location;
  final void Function(String) onGo;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final profile = auth.profile;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        boxShadow: [BoxShadow(color: AppColors.softShadow, blurRadius: 30, offset: Offset(0, 15))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _NavLink('Inicio', active: _isActive(location, 'home'), onTap: () => onGo('/')),
          const SizedBox(height: 20),
          _NavLink('Cursos', active: _isActive(location, 'catalog'), onTap: () => onGo('/catalog')),
          const SizedBox(height: 20),
          _NavLink('Ropa y accesorios', active: _isActive(location, 'shop'), onTap: () => onGo('/shop')),
          const SizedBox(height: 20),
          _NavLink('Planes', active: _isActive(location, 'subscription'), onTap: () => onGo('/subscription')),
          if (profile != null) ...[
            const SizedBox(height: 20),
            _NavLink('Mis cursos', active: _isActive(location, 'my-courses'), onTap: () => onGo('/my-courses')),
          ],
          if (auth.isAdmin) ...[
            const SizedBox(height: 20),
            _NavLink('Administración', active: _isActive(location, 'admin'), onTap: () => onGo('/admin')),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: _NavCta(
              expand: true,
              label: profile == null ? 'Ingresar' : 'Mi perfil',
              onTap: () => onGo(profile == null ? '/auth' : '/profile'),
            ),
          ),
        ],
      ),
    );
  }
}

class _UserDropdown extends StatelessWidget {
  const _UserDropdown({required this.onGo, required this.onSignOut});
  final void Function(String) onGo;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final profile = auth.profile;
    if (profile == null) return const SizedBox.shrink();

    return Container(
      width: 250,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        boxShadow: [BoxShadow(color: AppColors.softShadow, blurRadius: 30, offset: Offset(0, 14))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(profile.displayName ?? 'Perfil', style: AppText.serif(size: 17, color: AppColors.wine)),
                const SizedBox(height: 3),
                Text(profile.email,
                    overflow: TextOverflow.ellipsis, style: AppText.sans(size: 10, color: AppColors.mutedSoft)),
              ],
            ),
          ),
          _DropdownItem(icon: LucideIcons.bookOpen, label: 'Mis cursos', onTap: () => onGo('/my-courses')),
          _DropdownItem(icon: LucideIcons.user, label: 'Mi perfil', onTap: () => onGo('/profile')),
          if (auth.isAdmin) _DropdownItem(icon: LucideIcons.shield, label: 'Administración', onTap: () => onGo('/admin')),
          _DropdownItem(icon: LucideIcons.logOut, label: 'Cerrar sesión', onTap: onSignOut),
        ],
      ),
    );
  }
}

class _DropdownItem extends StatelessWidget {
  const _DropdownItem({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => HoverBuilder(
        onTap: onTap,
        builder: (context, hovered) => Container(
          color: hovered ? const Color(0xFFF8EBF0) : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Row(children: [
            Icon(icon, size: 15, color: hovered ? AppColors.rose : AppColors.wine),
            const SizedBox(width: 12),
            Text(label, style: AppText.sans(size: 12, color: hovered ? AppColors.rose : AppColors.navLink)),
          ]),
        ),
      );
}

class _ToastLayer extends StatelessWidget {
  const _ToastLayer();

  @override
  Widget build(BuildContext context) {
    final toast = context.watch<UiController>().toast;
    return Positioned(
      right: 24,
      bottom: 24,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.3), end: Offset.zero).animate(anim),
            child: child,
          ),
        ),
        child: toast == null
            ? const SizedBox.shrink()
            : Container(
                key: ValueKey(toast),
                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width - 48),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                decoration: const BoxDecoration(
                  color: AppColors.wine,
                  boxShadow: [BoxShadow(color: AppColors.shadow, blurRadius: 25, offset: Offset(0, 10))],
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(LucideIcons.check, size: 16, color: Colors.white),
                  const SizedBox(width: 9),
                  Flexible(child: Text(toast, style: AppText.sans(size: 11, color: Colors.white))),
                ]),
              ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Footer
// ---------------------------------------------------------------------------

class _Footer extends StatelessWidget {
  const _Footer({required this.onGo});
  final void Function(String) onGo;

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final small = Breakpoints.isSmall(context);
    final profile = context.watch<AuthController>().profile;
    final ui = context.read<UiController>();

    final brand = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const MoveaLogo(width: 160),
        const SizedBox(height: 19),
        Text('Una comunidad para bailar,\nconectar y vivir.',
            style: AppText.serif(size: 14, color: const Color(0xFFA27D8D), height: 1.5)),
      ],
    );

    final columns = <Widget>[
      _FooterColumn(title: 'Explora', links: [
        ('Cursos', () => onGo('/catalog')),
        ('Inicio', () => onGo('/')),
        if (profile != null) ('Mis cursos', () => onGo('/my-courses')),
      ]),
      _FooterColumn(
        title: 'Cuenta',
        links: profile == null
            ? [('Iniciar sesión', () => onGo('/auth'))]
            : [('Mi perfil', () => onGo('/profile')), ('Mi aprendizaje', () => onGo('/my-courses'))],
      ),
      _FooterColumn(title: 'Ayuda', links: [
        ('Contacto', () => ui.showToast('Escríbenos a hola@movea.dance')),
        ('Preguntas frecuentes', () => ui.showToast('Preguntas frecuentes disponibles muy pronto')),
      ]),
    ];

    final links = small
        ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < columns.length; i++) ...[if (i > 0) const SizedBox(height: 30), columns[i]],
          ])
        : Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < columns.length; i++) ...[
              if (i > 0) SizedBox(width: mobile || MediaQuery.sizeOf(context).width < 1100 ? 30 : 70),
              columns[i],
            ],
          ]);

    // Lucide eliminó los iconos de marca (Instagram/YouTube): se usan equivalentes genéricos.
    const socialIcons = [LucideIcons.camera, LucideIcons.squarePlay];
    final copyright = Text('© 2026 Movea', style: AppText.sans(size: 10, color: const Color(0xFFAB8E9B)));
    final social = mobile
        ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              for (final icon in socialIcons) ...[Icon(icon, size: 18, color: AppColors.wine), const SizedBox(width: 13)],
            ]),
            const SizedBox(height: 10),
            copyright,
          ])
        : Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 13,
            runSpacing: 10,
            children: [
              for (final icon in socialIcons) Icon(icon, size: 18, color: AppColors.wine),
              Padding(padding: const EdgeInsets.only(left: 10), child: copyright),
            ],
          );

    return Container(
      padding: EdgeInsets.fromLTRB(pagePadding(context), 58, pagePadding(context), 34),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
      child: mobile
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              brand,
              const SizedBox(height: 30),
              links,
              const SizedBox(height: 30),
              social,
            ])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 15, child: brand),
              const SizedBox(width: 30),
              links,
              const SizedBox(width: 30),
              Expanded(flex: 10, child: social),
            ]),
    );
  }
}

class _FooterColumn extends StatelessWidget {
  const _FooterColumn({required this.title, required this.links});
  final String title;
  final List<(String, VoidCallback)> links;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title.toUpperCase(),
              style: AppText.sans(size: 10, color: AppColors.wine, weight: FontWeight.w700, letterSpacingEm: 0.13)),
          const SizedBox(height: 16),
          for (final (label, onTap) in links)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: HoverBuilder(
                onTap: onTap,
                builder: (context, hovered) => Text(
                  label,
                  style: AppText.sans(size: 11, color: hovered ? AppColors.rose : const Color(0xFF967684)),
                ),
              ),
            ),
        ],
      );
}
