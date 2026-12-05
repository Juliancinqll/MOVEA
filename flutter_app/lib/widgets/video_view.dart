import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:video_player/video_player.dart';

import '../theme/app_theme.dart';
import '../utils/video_url.dart';
import 'drive_player.dart';
import 'youtube_video_view.dart';
import 'common.dart';

/// Reproductor sencillo con controles (equivalente a `<video controls>`).
class VideoView extends StatelessWidget {
  const VideoView({
    super.key,
    required this.url,
    this.autoPlay = true,
    this.startAt = Duration.zero,
    this.onPosition,
    this.onEnded,
    this.expectedDuration = Duration.zero,
  });

  final String url;
  final bool autoPlay;
  final Duration startAt;
  final ValueChanged<Duration>? onPosition;
  final VoidCallback? onEnded;

  /// Duración de la clase; en la vista incrustada de Drive (que no avisa del final)
  /// se usa para completar la clase tras ese tiempo más 5 segundos de margen.
  final Duration expectedDuration;

  @override
  Widget build(BuildContext context) {
    final id = youtubeVideoId(url);
    if (id != null) return YoutubeVideoView(key: ValueKey(id), videoId: id, startAt: startAt, onEnded: onEnded);
    final driveId = driveFileId(url);
    if (driveId != null) {
      return _DriveVideoView(
        key: ValueKey(driveId),
        fileId: driveId,
        autoPlay: autoPlay,
        startAt: startAt,
        onPosition: onPosition,
        onEnded: onEnded,
        expectedDuration: expectedDuration,
      );
    }
    return _DirectVideoView(url: url, autoPlay: autoPlay, startAt: startAt, onPosition: onPosition, onEnded: onEnded);
  }
}

/// Google Drive: primero intenta el archivo original con el reproductor de Movea
/// (sin marca de Drive, con avance y reanudación). Si Drive no lo entrega como video
/// —aviso de virus, archivo grande, límite de visitas—, en web recurre a la vista
/// previa incrustada de Drive, que a su vez puede fallar si Drive aún no procesó el archivo.
class _DriveVideoView extends StatefulWidget {
  const _DriveVideoView({super.key, required this.fileId, required this.autoPlay, required this.startAt, this.onPosition, this.onEnded, this.expectedDuration = Duration.zero});
  final String fileId;
  final Duration expectedDuration;
  final bool autoPlay;
  final Duration startAt;
  final ValueChanged<Duration>? onPosition;
  final VoidCallback? onEnded;
  @override
  State<_DriveVideoView> createState() => _DriveVideoViewState();
}

class _DriveVideoViewState extends State<_DriveVideoView> {
  bool _useEmbed = false;
  Timer? _embedTimer;

  void _fallbackToEmbed() {
    if (!mounted || _useEmbed) return;
    setState(() => _useEmbed = true);
  }

  void _onEmbedLoaded() {
    if (!mounted || _embedTimer != null) return;
    // Aproximación acordada para Drive: cuenta desde la carga del iframe.
    // No puede detectar pausas, adelantos ni el inicio real de reproducción.
    final d = widget.expectedDuration;
    if (d > Duration.zero) {
      _embedTimer = Timer(d + const Duration(seconds: 5), () {
        if (mounted) widget.onEnded?.call();
      });
    }
  }

  @override
  void dispose() {
    _embedTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_useEmbed) return DrivePlayer(fileId: widget.fileId, onLoaded: _onEmbedLoaded);
    return _DirectVideoView(
      url: driveDirectUrl(widget.fileId),
      autoPlay: widget.autoPlay,
      startAt: widget.startAt,
      onPosition: widget.onPosition,
      onEnded: widget.onEnded,
      onLoadFailed: kIsWeb ? _fallbackToEmbed : null,
    );
  }
}

class _DirectVideoView extends StatefulWidget {
  const _DirectVideoView({
    required this.url,
    required this.autoPlay,
    required this.startAt,
    this.onPosition,
    this.onEnded,
    this.onLoadFailed,
  });
  final String url;
  final bool autoPlay;
  final Duration startAt;
  final ValueChanged<Duration>? onPosition;
  final VoidCallback? onEnded;

  /// Si se indica, se llama cuando el archivo no se puede cargar como video
  /// (en lugar de mostrar el error), para que quien lo usa ofrezca una alternativa.
  final VoidCallback? onLoadFailed;
  @override
  State<_DirectVideoView> createState() => _VideoViewState();
}

class _VideoViewState extends State<_DirectVideoView> {
  VideoPlayerController? _ctrl;
  String? _error;
  bool _endedNotified = false;
  bool _showControls = true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void didUpdateWidget(covariant _DirectVideoView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _disposeCtrl();
      _init();
    }
  }

  Future<void> _init() async {
    _error = null;
    _endedNotified = false;
    final ctrl = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _ctrl = ctrl;
    ctrl.addListener(_onTick);
    try {
      // Con alternativa disponible no se espera indefinidamente a que Drive responda.
      final init = ctrl.initialize();
      await (widget.onLoadFailed == null ? init : init.timeout(const Duration(seconds: 20)));
    } catch (e) {
      if (!mounted || _ctrl != ctrl) return;
      final fallback = widget.onLoadFailed;
      if (fallback != null) {
        fallback();
      } else {
        setState(() => _error = 'No se pudo cargar el video.');
      }
      return;
    }
    if (!mounted || _ctrl != ctrl) return;
    try {
      if (widget.startAt > Duration.zero && widget.startAt < ctrl.value.duration) {
        await ctrl.seekTo(widget.startAt);
      }
      // El navegador puede bloquear la reproducción automática: queda el botón de play.
      if (widget.autoPlay) await ctrl.play();
    } catch (_) {}
    if (mounted && _ctrl == ctrl) setState(() {});
  }

  void _onTick() {
    final ctrl = _ctrl;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    widget.onPosition?.call(ctrl.value.position);
    final v = ctrl.value;
    if (!_endedNotified && v.duration > Duration.zero && v.position >= v.duration - const Duration(milliseconds: 300)) {
      _endedNotified = true;
      widget.onEnded?.call();
    }
    if (mounted) setState(() {});
  }

  void _disposeCtrl() {
    _ctrl?.removeListener(_onTick);
    _ctrl?.dispose();
    _ctrl = null;
  }

  @override
  void dispose() {
    _disposeCtrl();
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _ctrl;
    if (_error != null) {
      return Container(
        color: const Color(0xFF2F0B1E),
        alignment: Alignment.center,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(LucideIcons.alertCircle, color: AppColors.pinkEm, size: 28),
          const SizedBox(height: 10),
          Text(_error!, style: AppText.sans(size: 12, color: AppColors.pinkLight)),
        ]),
      );
    }
    if (ctrl == null || !ctrl.value.isInitialized) {
      return Container(
        color: const Color(0xFF2F0B1E),
        alignment: Alignment.center,
        child: const SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.pinkEm),
        ),
      );
    }

    final playing = ctrl.value.isPlaying;
    return MouseRegion(
      onEnter: (_) => setState(() => _showControls = true),
      onExit: (_) => setState(() => _showControls = !playing),
      child: GestureDetector(
        onTap: () => playing ? ctrl.pause() : ctrl.play(),
        child: Container(
          color: Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(child: AspectRatio(aspectRatio: ctrl.value.aspectRatio, child: VideoPlayer(ctrl))),
              if (!playing)
                Center(
                  child: Container(
                    width: 62,
                    height: 62,
                    decoration: const BoxDecoration(color: Color(0xE6FFFAFB), shape: BoxShape.circle),
                    child: const Icon(Icons.play_arrow_rounded, size: 34, color: AppColors.wine),
                  ),
                ),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: _showControls || !playing ? 1 : 0,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 20, 14, 10),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x002F0B1E), Color(0xCC2F0B1E)],
                      ),
                    ),
                    child: Row(
                      children: [
                        Clickable(
                          onTap: () => playing ? ctrl.pause() : ctrl.play(),
                          child: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 24),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: VideoProgressIndicator(
                            ctrl,
                            allowScrubbing: true,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            colors: const VideoProgressColors(
                              playedColor: AppColors.pinkEm,
                              bufferedColor: Color(0x55FFFFFF),
                              backgroundColor: Color(0x33FFFFFF),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '${_fmt(ctrl.value.position)} / ${_fmt(ctrl.value.duration)}',
                          style: AppText.sans(size: 10, color: Colors.white),
                        ),
                        const SizedBox(width: 10),
                        Clickable(
                          onTap: () => ctrl.setVolume(ctrl.value.volume > 0 ? 0 : 1),
                          child: Icon(
                            ctrl.value.volume > 0 ? LucideIcons.volume2 : LucideIcons.volumeX,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
