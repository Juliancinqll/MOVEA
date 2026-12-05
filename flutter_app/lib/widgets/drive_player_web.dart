import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/video_url.dart';

/// Reproduce un archivo de Google Drive incrustando su vista previa.
/// El archivo debe estar compartido como "Cualquier persona con el enlace".
///
/// La vista previa de Drive trae un botón "abrir en otra pestaña" en la esquina
/// superior derecha, dentro de su iframe: no se puede ocultar con estilos. Se tapa
/// con el logo de Movea (otro elemento HTML encima del iframe, porque un widget
/// de Flutter no recibiría los clics sobre un iframe). En pantalla completa, Drive
/// usa su propio modo y el botón vuelve a verse.
class DrivePlayer extends StatelessWidget {
  const DrivePlayer({super.key, required this.fileId, this.onLoaded});
  final String fileId;
  final VoidCallback? onLoaded;

  // En móvil el reproductor es pequeño: la tapa se reduce (sigue cubriendo el botón de Drive).
  static const _badgeWidth = 108.0;
  static const _badgeHeight = 60.0;
  static const _badgeWidthSmall = 76.0;
  static const _badgeHeightSmall = 46.0;
  // En ventanas pequeñas Drive desplaza y superpone sus controles.
  // Se escala el reproductor completo, conservando el encuadre y los controles.
  static const _minPlayerWidth = 800.0;

  void _configureFrame(Object element) {
    final iframe = element as JSObject;
    iframe.setProperty('onload'.toJS, ((JSAny? _) => onLoaded?.call()).toJS);
    iframe.setProperty('src'.toJS, driveEmbedUrl(fileId).toJS);
    iframe.setProperty('title'.toJS, 'Clase'.toJS);
    iframe.setProperty('allow'.toJS, 'autoplay; fullscreen; encrypted-media'.toJS);
    iframe.setProperty('allowFullscreen'.toJS, true.toJS);
    iframe.setProperty('referrerPolicy'.toJS, 'no-referrer'.toJS);
    final style = iframe.getProperty<JSObject>('style'.toJS);
    style.setProperty('border'.toJS, 'none'.toJS);
    style.setProperty('width'.toJS, '100%'.toJS);
    style.setProperty('height'.toJS, '100%'.toJS);
    style.setProperty('display'.toJS, 'block'.toJS);
    style.setProperty('colorScheme'.toJS, 'light'.toJS);
  }

  void _configureBadge(Object element) {
    final badge = element as JSObject;
    final logo = ui_web.assetManager.getAssetUrl('assets/images/logo.svg');
    final cream = (AppColors.background.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
    final style = badge.getProperty<JSObject>('style'.toJS);
    for (final (name, value) in [
      ('width', '100%'),
      ('height', '100%'),
      ('boxSizing', 'border-box'),
      ('padding', '5px 8px'),
      ('backgroundColor', '#$cream'),
      ('backgroundImage', "url('$logo')"),
      ('backgroundRepeat', 'no-repeat'),
      ('backgroundPosition', 'center'),
      ('backgroundSize', 'contain'),
      ('backgroundOrigin', 'content-box'),
      ('borderBottomLeftRadius', '8px'),
      ('userSelect', 'none'),
      ('cursor', 'default'),
    ]) {
      style.setProperty(name.toJS, value.toJS);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      final height = constraints.maxHeight;
      if (width <= 0 || height <= 0) return const SizedBox.shrink();
      final small = width < 600;
      final playerWidth = width < _minPlayerWidth ? _minPlayerWidth : width;
      final playerHeight = height * playerWidth / width;
      return ColoredBox(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRect(
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: playerWidth,
                  height: playerHeight,
                  child: HtmlElementView.fromTagName(tagName: 'iframe', onElementCreated: _configureFrame),
                ),
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              width: small ? _badgeWidthSmall : _badgeWidth,
              height: small ? _badgeHeightSmall : _badgeHeight,
              child: HtmlElementView.fromTagName(tagName: 'div', onElementCreated: _configureBadge),
            ),
          ],
        ),
      );
    });
  }
}
