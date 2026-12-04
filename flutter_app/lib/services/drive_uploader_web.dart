import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Fallo de subida con un mensaje apto para mostrar al administrador.
class DriveUploadException implements Exception {
  DriveUploadException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Puente con `web/drive_upload.js`. El Client ID de OAuth se pasa al compilar:
/// `flutter run -d chrome --dart-define=GOOGLE_CLIENT_ID=xxx.apps.googleusercontent.com`
class DriveUploader {
  const DriveUploader._();

  static const _clientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
  static const _apiKey = String.fromEnvironment('GOOGLE_API_KEY');
  static const _accept = 'video/*';

  static JSObject? get _drive => globalContext.getProperty<JSObject?>('moveaDrive'.toJS);

  static bool get available => _clientId.isNotEmpty && _drive != null;

  static bool get connected => available && (_drive!.callMethod<JSBoolean>('isConnected'.toJS)).toDart;

  /// Abre la ventana de Google. Llamar desde un clic.
  static Future<void> connect() async {
    if (!available) throw DriveUploadException('Falta configurar GOOGLE_CLIENT_ID.');
    try {
      await _drive!.callMethod<JSPromise>('connect'.toJS, _clientId.toJS).toDart;
    } catch (e) {
      throw DriveUploadException(_message(e));
    }
  }

  /// Hay API Key: se puede elegir una carpeta existente de Drive.
  static bool get canPickFolder => available && _apiKey.isNotEmpty;

  /// Nombre de la carpeta elegida, o null si se usa la carpeta "Movea" automática.
  static String? get folderName {
    if (!available) return null;
    return _drive!.callMethod<JSString?>('folderName'.toJS)?.toDart;
  }

  static void clearFolder() => _drive?.callMethod<JSAny?>('clearFolder'.toJS);

  /// Abre el selector de carpetas de Google. Devuelve el nombre elegido o null.
  static Future<String?> pickFolder() async {
    if (!connected) throw DriveUploadException('Conecta Google Drive primero.');
    if (_apiKey.isEmpty) throw DriveUploadException('Falta configurar GOOGLE_API_KEY.');
    try {
      final name = await _drive!.callMethod<JSPromise<JSString?>>('pickFolder'.toJS, _apiKey.toJS).toDart;
      return name?.toDart;
    } catch (e) {
      throw DriveUploadException(_message(e));
    }
  }

  /// Abre el selector de archivos y sube el video. Devuelve el id del archivo
  /// en Drive, o null si no se eligió nada. Llamar desde un clic.
  static Future<String?> pickAndUpload(void Function(double progress) onProgress) async {
    if (!connected) throw DriveUploadException('Conecta Google Drive primero.');
    try {
      final id = await _drive!
          .callMethod<JSPromise<JSString?>>(
            'pickAndUpload'.toJS,
            _accept.toJS,
            ((JSNumber p) => onProgress(p.toDartDouble)).toJS,
          )
          .toDart;
      return id?.toDart;
    } catch (e) {
      throw DriveUploadException(_message(e));
    }
  }

  static String _message(Object e) {
    if (e is JSObject) {
      final m = e.getProperty<JSAny?>('userMessage'.toJS);
      if (m.isA<JSString>()) return (m as JSString).toDart;
    }
    return 'No se pudo subir el video. Inténtalo de nuevo.';
  }
}
