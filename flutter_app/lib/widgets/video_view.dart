import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:video_player/video_player.dart';

import '../theme/app_theme.dart';
import 'common.dart';

/// Reproductor sencillo con controles (equivalente a `<video controls>`).
class VideoView extends StatefulWidget {
  const VideoView({
    super.key,
    required this.url,
    this.autoPlay = true,
    this.startAt = Duration.zero,
    this.onPosition,
    this.onEnded,
  });

  final String url;
  final bool autoPlay;
  final Duration startAt;
  final ValueChanged<Duration>? onPosition;
  final VoidCallback? onEnded;

  @override
  State<VideoView> createState() => _VideoViewState();
}

class _VideoViewState extends State<VideoView> {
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
  void didUpdateWidget(covariant VideoView oldWidget) {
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
      await ctrl.initialize();
      if (!mounted || _ctrl != ctrl) return;
      if (widget.startAt > Duration.zero && widget.startAt < ctrl.value.duration) {
        await ctrl.seekTo(widget.startAt);
      }
      if (widget.autoPlay) await ctrl.play();
      setState(() {});
    } catch (e) {
      if (mounted) setState(() => _error = 'No se pudo cargar el video.');
    }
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
