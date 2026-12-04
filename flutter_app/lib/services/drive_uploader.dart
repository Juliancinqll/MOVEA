// Subida de videos a Google Drive (solo web). En otras plataformas no hay
// subida y `DriveUploader.available` es falso.
export 'drive_uploader_stub.dart' if (dart.library.js_interop) 'drive_uploader_web.dart';
