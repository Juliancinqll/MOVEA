import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../data/bundled_product_images.dart';
import '../data/bundled_course_images.dart';
import '../theme/app_theme.dart';

/// Detecta hover (desktop/web) y entrega el estado al builder.
class HoverBuilder extends StatefulWidget {
  const HoverBuilder({super.key, required this.builder, this.onTap, this.cursor});

  final Widget Function(BuildContext context, bool hovered) builder;
  final VoidCallback? onTap;
  final MouseCursor? cursor;

  @override
  State<HoverBuilder> createState() => _HoverBuilderState();
}

class _HoverBuilderState extends State<HoverBuilder> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.cursor ?? (widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer),
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: widget.builder(context, _hovered),
      ),
    );
  }
}

/// Tooltip que se dibuja en el Overlay raíz.
///
/// El `Tooltip` de Material usa el Overlay más cercano. Dentro de las páginas ese
/// Overlay es el del navegador anidado del router, que vive dentro de un scroll sin
/// altura acotada: al pasar el mouse el layout lanza "RenderBox.size accessed beyond
/// the scope of resize..." y después "Cannot hit test a render box that has never
/// been laid out" en bucle. El Overlay raíz sí tiene tamaño acotado.
class MoveaTooltip extends StatefulWidget {
  const MoveaTooltip({super.key, required this.message, required this.child});

  final String message;
  final Widget child;

  @override
  State<MoveaTooltip> createState() => _MoveaTooltipState();
}

class _MoveaTooltipState extends State<MoveaTooltip> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  Timer? _timer;

  void _show() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 400), () {
      if (mounted && !_portal.isShowing) _portal.show();
    });
  }

  void _hide() {
    _timer?.cancel();
    if (_portal.isShowing) _portal.hide();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      tooltip: widget.message,
      child: MouseRegion(
        onEnter: (_) => _show(),
        onExit: (_) => _hide(),
        child: CompositedTransformTarget(
          link: _link,
          child: OverlayPortal(
            controller: _portal,
            overlayLocation: OverlayChildLocation.rootOverlay,
            overlayChildBuilder: (context) => Align(
              alignment: Alignment.topLeft,
              child: CompositedTransformFollower(
                link: _link,
                showWhenUnlinked: false,
                targetAnchor: Alignment.bottomCenter,
                followerAnchor: Alignment.topCenter,
                offset: const Offset(0, 8),
                child: IgnorePointer(
                  child: Material(
                    color: AppColors.wine,
                    borderRadius: BorderRadius.circular(3),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      child: Text(widget.message, style: AppText.sans(size: 11, color: Colors.white)),
                    ),
                  ),
                ),
              ),
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Área clickable sin efectos (equivale a `<button>` sin estilos).
class Clickable extends StatelessWidget {
  const Clickable({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: child),
      );
}

/// `.section-wrap { width: min(1180px, 89.2%); margin: 0 auto; }`
class SectionWrap extends StatelessWidget {
  const SectionWrap({super.key, required this.child, this.padding = EdgeInsets.zero});
  final Widget child;
  final EdgeInsets padding;

  static double widthOf(BuildContext context) => math.min(1180, MediaQuery.sizeOf(context).width * 0.892);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Center(child: SizedBox(width: widthOf(context), child: child)),
    );
  }
}

/// `.section-kicker` / `.eyebrow`
class Kicker extends StatelessWidget {
  const Kicker(this.text, {super.key, this.light = false, this.withLine = false});
  final String text;
  final bool light;
  final bool withLine;

  @override
  Widget build(BuildContext context) {
    final color = light ? AppColors.marqueeStar : AppColors.rose;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (withLine) ...[
          Container(width: 32, height: 1, color: color),
          const SizedBox(width: 12),
        ],
        Flexible(child: Text(text.toUpperCase(), style: AppText.kicker(color: color))),
      ],
    );
  }
}

/// Título con partes en `<em>` (cursiva + color de acento).
/// Uso: EmTitle(const [('Clases para\n', false), ('sentirte viva.', true)], size: 60)
class EmTitle extends StatelessWidget {
  const EmTitle(
    this.parts, {
    super.key,
    required this.size,
    this.color = AppColors.heading,
    this.emColor = AppColors.rose,
    this.height = 1.02,
    this.textAlign = TextAlign.start,
  });

  final List<(String, bool)> parts;
  final double size;
  final Color color;
  final Color emColor;
  final double height;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final base = AppText.display(size, color: color, height: height);
    return Text.rich(
      TextSpan(
        children: [
          for (final (text, em) in parts)
            TextSpan(
              text: text,
              style: em ? base.copyWith(color: emColor, fontStyle: FontStyle.italic) : base,
            ),
        ],
      ),
      textAlign: textAlign,
    );
  }
}

enum MoveaButtonVariant { dark, wine, light }

/// `.button` + `.button-dark` / `.button-wine` / `.button-light`
class MoveaButton extends StatelessWidget {
  const MoveaButton({
    super.key,
    required this.label,
    this.icon,
    this.leadingIcon,
    this.onPressed,
    this.variant = MoveaButtonVariant.wine,
    this.fullWidth = false,
    this.loading = false,
  });

  final String label;
  final IconData? icon;
  final IconData? leadingIcon;
  final VoidCallback? onPressed;
  final MoveaButtonVariant variant;
  final bool fullWidth;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (variant) {
      MoveaButtonVariant.dark => (AppColors.wine, Colors.white),
      MoveaButtonVariant.wine => (AppColors.rose, Colors.white),
      MoveaButtonVariant.light => (AppColors.pinkLight, const Color(0xFF671D39)),
    };
    final disabled = onPressed == null || loading;

    return HoverBuilder(
      onTap: disabled ? null : onPressed,
      builder: (context, hovered) {
        final lift = hovered && !disabled;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          transform: Matrix4.translationValues(0, lift ? -3 : 0, 0),
          constraints: const BoxConstraints(minHeight: 49),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          decoration: BoxDecoration(
            color: disabled ? bg.withAlpha(0xB3) : bg,
            boxShadow: lift ? const [BoxShadow(color: AppColors.shadow, blurRadius: 25, offset: Offset(0, 10))] : null,
          ),
          child: Row(
            mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (leadingIcon != null && !loading) ...[
                Icon(leadingIcon, size: 16, color: fg),
                const SizedBox(width: 10),
              ],
              // Flexible: un texto largo salta de línea en vez de desbordar la tarjeta.
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    loading ? 'Procesando...' : label,
                    textAlign: TextAlign.center,
                    style: AppText.sans(size: 11, color: fg, letterSpacingEm: 0.02, weight: FontWeight.w500),
                  ),
                ),
              ),
              if (icon != null && !loading) ...[
                const SizedBox(width: 18),
                Icon(icon, size: 17, color: fg),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// `.text-link` — texto subrayado con flecha.
class TextLink extends StatelessWidget {
  const TextLink({super.key, required this.label, this.icon = LucideIcons.arrowRight, this.onTap, this.color = AppColors.wine});
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return HoverBuilder(
      onTap: onTap,
      builder: (context, hovered) => Container(
        padding: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: hovered ? AppColors.rose : const Color(0xFFC889A4))),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: AppText.sans(size: 11, color: hovered ? AppColors.rose : color)),
            if (icon != null) ...[
              const SizedBox(width: 13),
              Icon(icon, size: 15, color: hovered ? AppColors.rose : color),
            ],
          ],
        ),
      ),
    );
  }
}

/// `.outline-button.light-outline`
class OutlineLightButton extends StatelessWidget {
  const OutlineLightButton({super.key, required this.label, this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return HoverBuilder(
      onTap: onTap,
      builder: (context, hovered) => AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 14),
        decoration: BoxDecoration(
          color: hovered ? const Color(0x14FFFFFF) : Colors.transparent,
          border: Border.all(color: AppColors.outlineLight),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: AppText.sans(size: 11, color: AppColors.outlineLightText)),
            const SizedBox(width: 14),
            const Icon(LucideIcons.arrowRight, size: 16, color: AppColors.outlineLightText),
          ],
        ),
      ),
    );
  }
}

/// Botón pequeño "Añadir" de las tarjetas (`.add-btn`).
class AddButton extends StatelessWidget {
  const AddButton({super.key, required this.label, this.icon, this.onTap, this.inCart = false, this.dark = false});
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool inCart;

  /// Para tarjetas con fondo vino (texto claro).
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final bg = inCart
        ? Colors.transparent
        : dark
            ? AppColors.cardArrowBg
            : AppColors.wine;
    final fg = inCart
        ? (dark ? Colors.white : AppColors.wine)
        : dark
            ? AppColors.wine
            : Colors.white;
    return HoverBuilder(
      onTap: inCart ? null : onTap,
      builder: (context, hovered) => AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: hovered && !inCart ? (dark ? Colors.white : AppColors.rose) : bg,
          borderRadius: BorderRadius.circular(30),
          border: inCart ? Border.all(color: fg.withAlpha(0x66)) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 6)],
            Text(label, style: AppText.sans(size: 10, color: fg, weight: FontWeight.w600, letterSpacingEm: 0.04)),
          ],
        ),
      ),
    );
  }
}

/// Botón circular (`.card-arrow`, `.modal-close`, etc.)
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 37,
    this.iconSize = 18,
    this.background = AppColors.cardArrowBg,
    this.foreground = AppColors.wine,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final Color background;
  final Color foreground;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final btn = HoverBuilder(
      onTap: onTap,
      builder: (context, hovered) => AnimatedScale(
        scale: hovered ? 1.08 : 1,
        duration: const Duration(milliseconds: 200),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: background, shape: BoxShape.circle),
          child: Icon(icon, size: iconSize, color: foreground),
        ),
      ),
    );
    return tooltip == null ? btn : MoveaTooltip(message: tooltip!, child: btn);
  }
}

/// Imagen del catálogo (local cuando está incluida) o de red, con saturación.
class MoveaImage extends StatelessWidget {
  const MoveaImage(
    this.url, {
    super.key,
    this.saturation = 0.72,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.placeholderColor = const Color(0xFFD8B3C4),
  });

  final String? url;
  final double saturation;
  final BoxFit fit;
  final Alignment alignment;
  final Color placeholderColor;

  static List<double> saturationMatrix(double s) {
    const r = 0.2126, g = 0.7152, b = 0.0722;
    final sr = (1 - s) * r, sg = (1 - s) * g, sb = (1 - s) * b;
    return [
      sr + s, sg, sb, 0, 0, //
      sr, sg + s, sb, 0, 0, //
      sr, sg, sb + s, 0, 0, //
      0, 0, 0, 1, 0,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(color: placeholderColor);
    if (url == null || url!.isEmpty) return placeholder;
    final asset = bundledProductImages[url] ?? bundledCourseImages[url];
    Widget networkImage() => Image.network(
          url!,
          fit: fit,
          alignment: alignment,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, __, ___) => placeholder,
          loadingBuilder: (context, child, progress) => progress == null ? child : placeholder,
        );
    return ColorFiltered(
      colorFilter: ColorFilter.matrix(saturationMatrix(saturation)),
      child: asset == null
          ? networkImage()
          : Image.asset(
              asset,
              fit: fit,
              alignment: alignment,
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (_, __, ___) => networkImage(),
            ),
    );
  }
}

/// Grid responsivo con filas de igual altura (como CSS grid).
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({super.key, required this.columns, required this.children, this.gap = 19, this.rowGap});

  final int columns;
  final List<Widget> children;
  final double gap;
  final double? rowGap;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final slice = children.sublist(i, math.min(i + columns, children.length));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var j = 0; j < columns; j++) ...[
                if (j > 0) SizedBox(width: gap),
                Expanded(child: j < slice.length ? slice[j] : const SizedBox.shrink()),
              ],
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) SizedBox(height: rowGap ?? gap),
          rows[i],
        ],
      ],
    );
  }
}

/// Línea separadora `1px solid #eadde2`.
class HairLine extends StatelessWidget {
  const HairLine({super.key, this.color = AppColors.border});
  final Color color;
  @override
  Widget build(BuildContext context) => Container(height: 1, color: color);
}

/// Foto de perfil: acepta URL normal o `data:image/...;base64,...`
/// (las fotos subidas en el backend local). Sin foto muestra la inicial.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, this.url, this.name, this.size = 30});
  final String? url;
  final String? name;
  final double size;

  @override
  Widget build(BuildContext context) {
    Widget? image;
    final u = url;
    if (u != null && u.startsWith('data:')) {
      try {
        image = Image.memory(base64Decode(u.substring(u.indexOf(',') + 1)), fit: BoxFit.cover, gaplessPlayback: true);
      } catch (_) {}
    } else if (u != null && u.isNotEmpty) {
      image = Image.network(u, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink());
    }
    final initial = (name?.trim().isNotEmpty ?? false) ? name!.trim()[0].toUpperCase() : null;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: AppColors.cardRose, shape: BoxShape.circle),
      child: image ??
          (initial != null
              ? Text(initial, style: AppText.serif(size: size * 0.45, color: AppColors.wine))
              : Icon(LucideIcons.user, size: size * 0.55, color: AppColors.wine)),
    );
  }
}

/// Barra de progreso fina con el estilo de la marca.
class MoveaProgressBar extends StatelessWidget {
  const MoveaProgressBar({super.key, required this.value, this.color = AppColors.rose, this.track = AppColors.border});
  final double value;
  final Color color;
  final Color track;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(value: value.clamp(0, 1), minHeight: 5, color: color, backgroundColor: track),
      );
}
