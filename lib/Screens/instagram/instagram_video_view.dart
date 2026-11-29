import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../theme/app_text_styles.dart';
import '../../widgets/app_network_image.dart';
import 'instagram_media_tile.dart';
import 'instagram_models.dart';

/// A video post / reel / story.
///
/// The website links every video out to Instagram. Here, when the server
/// includes a playable file (`videoUrl`), the thumbnail turns into an inline
/// player on tap (or straight away with [autoPlay]); otherwise the play
/// button opens the post on Instagram. A file that fails to play falls back
/// to the same link.
class InstagramVideoView extends StatefulWidget {
  final InstagramMedia item;
  final BoxFit fit;
  final bool autoPlay;

  const InstagramVideoView({
    super.key,
    required this.item,
    this.fit = BoxFit.contain,
    this.autoPlay = false,
  });

  @override
  State<InstagramVideoView> createState() => _InstagramVideoViewState();
}

class _InstagramVideoViewState extends State<InstagramVideoView> {
  VideoPlayerController? _controller;
  bool _starting = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (widget.autoPlay && widget.item.videoUrl != null) _start();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final url = widget.item.videoUrl;
    if (url == null || _failed) {
      await openInstagramLink(context, widget.item.permalink);
      return;
    }
    setState(() => _starting = true);
    final controller = VideoPlayerController.networkUrl(Uri.parse(url));
    try {
      await controller.initialize();
      if (!mounted) {
        controller.dispose();
        return;
      }
      await controller.setLooping(true);
      await controller.play();
      if (!mounted) {
        controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _starting = false;
      });
    } catch (e) {
      debugPrint('Instagram video play error: $e');
      controller.dispose();
      if (!mounted) return;
      setState(() {
        _starting = false;
        _failed = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Could not play this video here. '
                'Tap play to open it on Instagram.')),
      );
    }
  }

  void _togglePlay() {
    final c = _controller;
    if (c == null) return;
    c.value.isPlaying ? c.pause() : c.play();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    if (c != null && c.value.isInitialized) {
      return GestureDetector(
        onTap: _togglePlay,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: c.value.aspectRatio == 0 ? 9 / 16 : c.value.aspectRatio,
                child: VideoPlayer(c),
              ),
            ),
            if (!c.value.isPlaying) const _PlayBadge(),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: VideoProgressIndicator(c, allowScrubbing: true),
            ),
          ],
        ),
      );
    }

    return GestureDetector(
      onTap: _starting ? null : _start,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AppNetworkImage(
            url: widget.item.image,
            fit: widget.fit,
            placeholderIcon: Icons.videocam_outlined,
          ),
          Center(
            child: _starting
                ? const CircularProgressIndicator(color: Colors.white)
                : const _PlayBadge(),
          ),
          if (widget.item.videoUrl == null || _failed)
            Positioned(
              left: 0,
              right: 0,
              bottom: 12,
              child: Text(
                'Plays on Instagram',
                textAlign: TextAlign.center,
                style: AppTextStyles.captionMedium.copyWith(
                  color: Colors.white,
                  shadows: const [Shadow(color: Colors.black87, blurRadius: 6)],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PlayBadge extends StatelessWidget {
  const _PlayBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 64,
      decoration: const BoxDecoration(
        color: Colors.black45,
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.play_arrow_rounded, size: 42, color: Colors.white),
    );
  }
}
