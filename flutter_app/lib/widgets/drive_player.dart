// Reproductor de Google Drive: en web incrusta la vista previa de Drive en un
// iframe (el alumno nunca ve la URL en la interfaz). En otras plataformas no se
// usa: `VideoView` recurre al reproductor nativo con la descarga directa.
export 'drive_player_stub.dart' if (dart.library.js_interop) 'drive_player_web.dart';
