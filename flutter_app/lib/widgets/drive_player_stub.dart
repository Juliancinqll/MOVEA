import 'package:flutter/widgets.dart';

/// Marcador para plataformas sin iframe; `VideoView` no lo usa fuera de web.
class DrivePlayer extends StatelessWidget {
  const DrivePlayer({super.key, required this.fileId, this.onLoaded});
  final String fileId;
  final VoidCallback? onLoaded;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
