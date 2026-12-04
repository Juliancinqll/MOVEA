import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../services/drive_uploader.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Sube un video al Drive del administrador y entrega su enlace de visualización.
/// Se oculta si no hay Client ID de Google configurado o fuera de la web.
class DriveUploadButton extends StatefulWidget {
  const DriveUploadButton({super.key, required this.onUploaded});

  /// Recibe el enlace `https://drive.google.com/file/d/ID/view`.
  final ValueChanged<String> onUploaded;

  @override
  State<DriveUploadButton> createState() => _DriveUploadButtonState();
}

class _DriveUploadButtonState extends State<DriveUploadButton> {
  bool _busy = false;
  double? _progress;
  String? _error;
  String? _done;

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _error = null;
      _done = null;
      _progress = null;
    });
    try {
      if (!DriveUploader.connected) {
        // Primer clic: solo autoriza. El selector de archivos exige otro clic.
        await DriveUploader.connect();
      } else {
        final id = await DriveUploader.pickAndUpload((p) {
          if (mounted) setState(() => _progress = p);
        });
        if (id != null) {
          widget.onUploaded('https://drive.google.com/file/d/$id/view');
          _done = 'Video subido. Drive tarda unos minutos en procesarlo antes de poder reproducirlo.';
        }
      }
    } on DriveUploadException catch (e) {
      _error = e.message;
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _progress = null;
      });
    }
  }

  Future<void> _pickFolder() async {
    setState(() {
      _busy = true;
      _error = null;
      _done = null;
    });
    try {
      await DriveUploader.pickFolder();
    } on DriveUploadException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!DriveUploader.available) return const SizedBox.shrink();
    final connected = DriveUploader.connected;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MoveaButton(
            label: _busy && _progress != null
                ? 'Subiendo ${(_progress! * 100).round()}%'
                : connected
                    ? 'Subir video a Google Drive'
                    : 'Conectar Google Drive',
            leadingIcon: connected ? LucideIcons.upload : LucideIcons.link,
            variant: MoveaButtonVariant.light,
            loading: _busy,
            onPressed: _run,
          ),
          if (connected && DriveUploader.canPickFolder) ...[
            const SizedBox(height: 8),
            Row(children: [
              Flexible(
                child: Text(
                  DriveUploader.folderName != null ? 'Carpeta: ${DriveUploader.folderName}' : 'Carpeta: "Movea" (automática)',
                  style: AppText.sans(size: 13, color: AppColors.muted),
                ),
              ),
              TextButton(onPressed: _busy ? null : _pickFolder, child: const Text('Elegir carpeta')),
              if (DriveUploader.folderName != null)
                TextButton(onPressed: _busy ? null : () => setState(DriveUploader.clearFolder), child: const Text('Quitar')),
            ]),
          ],
          if (_progress != null) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(value: _progress, color: AppColors.rose, backgroundColor: AppColors.border),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: AppText.sans(size: 13, color: AppColors.rose)),
          ],
          if (_done != null) ...[
            const SizedBox(height: 8),
            Text(_done!, style: AppText.sans(size: 13, color: AppColors.muted)),
          ],
        ],
      ),
    );
  }
}
