/// Accept only actual YouTube hosts, never lookalike domains or arbitrary HTML.
String? youtubeVideoId(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null || !['https', 'http'].contains(uri.scheme)) return null;
  final host = uri.host.toLowerCase();
  String? id;
  if (host == 'youtu.be') {
    id = uri.pathSegments.firstOrNull;
  } else if ([
    'youtube.com',
    'www.youtube.com',
    'm.youtube.com',
    'youtube-nocookie.com',
    'www.youtube-nocookie.com'
  ].contains(host)) {
    if (uri.path == '/watch') {
      id = uri.queryParameters['v'];
    } else if (uri.pathSegments.length >= 2 &&
        ['embed', 'shorts', 'live'].contains(uri.pathSegments.first)) {
      id = uri.pathSegments[1];
    }
  }
  return id != null && RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(id) ? id : null;
}

/// ID de un archivo de Google Drive a partir de los enlaces habituales:
/// `/file/d/ID/view`, `/file/u/0/d/ID`, `/open?id=ID` y `/uc?id=ID`.
/// Solo acepta hosts reales de Drive, nunca dominios parecidos.
String? driveFileId(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null || uri.scheme != 'https') return null;
  final host = uri.host.toLowerCase();
  if (host != 'drive.google.com' && host != 'drive.usercontent.google.com') return null;
  String? id;
  final segments = uri.pathSegments;
  final d = segments.indexOf('d');
  if (segments.isNotEmpty && segments.first == 'file' && d != -1 && d + 1 < segments.length) {
    id = segments[d + 1];
  } else if (['/open', '/uc', '/download'].contains(uri.path)) {
    id = uri.queryParameters['id'];
  }
  return id != null && RegExp(r'^[a-zA-Z0-9_-]{10,}$').hasMatch(id) ? id : null;
}

/// Vista previa incrustable de Drive (se usa en un iframe en web).
String driveEmbedUrl(String id) => 'https://drive.google.com/file/d/$id/preview';

/// Descarga directa de Drive (se usa con el reproductor nativo en móvil).
String driveDirectUrl(String id) => 'https://drive.google.com/uc?export=download&id=$id';

String? validateVideoUrl(String value) {
  if (value.trim().isEmpty) return null;
  if (youtubeVideoId(value) != null) return null;
  if (driveFileId(value) != null) return null;
  final uri = Uri.tryParse(value.trim());
  if (uri != null &&
      uri.scheme == 'https' &&
      uri.host.isNotEmpty &&
      ['.mp4', '.webm', '.m3u8'].any(uri.path.toLowerCase().endsWith)) {
    return null;
  }
  return 'Usa un enlace de YouTube, de Google Drive o un archivo de video HTTPS (.mp4, .webm, .m3u8).';
}
