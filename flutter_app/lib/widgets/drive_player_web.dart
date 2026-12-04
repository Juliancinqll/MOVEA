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
  const DrivePlayer({super.key, required this.fileId});
  final String fileId;

  static const _badgeWidth = 108.0;
  static const _badgeHeight = 60.0;

  void _configureFrame(Object element) {
    final iframe = element as JSObject;
    iframe.setProperty('src'.toJS, driveEmbedUrl(fileId).toJS);
    iframe.setProperty('title'.toJS, 'Clase'.toJS);
    iframe.setProperty('allow'.toJS, 'autoplay; fullscreen; encrypted-media'.toJS);
    iframe.setProperty('allowFullscreen'.toJS, true.toJS);
    iframe.setProperty('referrerPolicy'.toJS, 'no-referrer'.toJS);
    final style = iframe.getProperty<JSObject>('style'.toJS);
    style.setProperty('border'.toJS, 'none'.toJS);
    style.setProperty('width'.toJS, '100%'.toJS);
    style.setProperty('height'.toJS, '100%'.toJS);
  }

  void _configureBadge(Object element) {
    final badge = element as JSObject;
    final logo = ui_web.assetManager.getAssetUrl('assets/images/logo.png');
    final cream = (AppColors.background.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
    final style = badge.getProperty<JSObject>('style'.toJS);
    // Igual que MoveaLogo: el logo (fondo blanco) se mezcla en multiplicación con el crema.
    for (final (name, value) in [
      ('width', '100%'),
      ('height', '100%'),
      ('boxSizing', 'border-box'),
      ('padding', '5px 8px'),
      ('backgroundColor', '#$cream'),
      ('backgroundImage', "url('$logo')"),
      ('backgroundBlendMode', 'multiply'),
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
  Widget build(BuildContext context) => ColoredBox(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            HtmlElementView.fromTagName(tagName: 'iframe', onElementCreated: _configureFrame),
            Positioned(
              top: 0,
              right: 0,
              width: _badgeWidth,
              height: _badgeHeight,
              child: HtmlElementView.fromTagName(tagName: 'div', onElementCreated: _configureBadge),
            ),
          ],
        ),
      );
}
