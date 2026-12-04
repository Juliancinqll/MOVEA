import 'dart:async';
import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

class YoutubeVideoView extends StatefulWidget {
  const YoutubeVideoView(
      {super.key,
      required this.videoId,
      this.startAt = Duration.zero,
      this.onEnded});
  final String videoId;
  final Duration startAt;
  final VoidCallback? onEnded;
  @override
  State<YoutubeVideoView> createState() => _YoutubeVideoViewState();
}

class _YoutubeVideoViewState extends State<YoutubeVideoView> {
  late final YoutubePlayerController _controller;
  StreamSubscription<YoutubePlayerValue>? _subscription;
  bool _hasError = false;
  bool _ended = false;

  @override
  void initState() {
    super.initState();
    _controller = YoutubePlayerController.fromVideoId(
      videoId: widget.videoId,
      autoPlay: false,
      startSeconds: widget.startAt.inSeconds.toDouble(),
      // Ajustes permitidos por YouTube para reducir su aspecto: los videos
      // sugeridos son solo del propio canal, sin anotaciones y barra blanca.
      params: const YoutubePlayerParams(
        showControls: true,
        showFullscreenButton: true,
        strictRelatedVideos: true,
        showVideoAnnotations: false,
        color: 'white',
      ),
    );
    _subscription = _controller.stream.listen((value) {
      if (!mounted) return;
      if (_hasError != value.hasError) {
        setState(() => _hasError = value.hasError);
      }
      if (value.playerState == PlayerState.ended && !_ended) {
        _ended = true;
        widget.onEnded?.call();
      }
      if (value.playerState == PlayerState.playing) _ended = false;
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _hasError
      ? const ColoredBox(
          color: Colors.black,
          child: Center(
              child: Padding(
            padding: EdgeInsets.all(20),
            child: Text(
                'Este video no está disponible para reproducirse aquí. Contacta con la escuela.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white)),
          )))
      : YoutubePlayer(controller: _controller, aspectRatio: 16 / 9);
}
