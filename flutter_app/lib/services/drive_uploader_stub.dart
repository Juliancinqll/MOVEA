/// Fallo de subida con un mensaje apto para mostrar al administrador.
class DriveUploadException implements Exception {
  DriveUploadException(this.message);
  final String message;
  @override
  String toString() => message;
}

class DriveUploader {
  const DriveUploader._();

  static bool get available => false;
  static bool get connected => false;

  static bool get canPickFolder => false;
  static String? get folderName => null;
  static void clearFolder() {}
  static Future<String?> pickFolder() async => throw DriveUploadException('La subida a Drive solo funciona en la web.');

  static Future<void> connect() async => throw DriveUploadException('La subida a Drive solo funciona en la web.');

  static Future<String?> pickAndUpload(void Function(double progress) onProgress, {String accept = 'video/*'}) async =>
      throw DriveUploadException('La subida a Drive solo funciona en la web.');
}
