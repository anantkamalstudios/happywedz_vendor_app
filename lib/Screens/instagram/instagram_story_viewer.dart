import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_text_styles.dart';
import '../../widgets/app_network_image.dart';
import 'instagram_media_tile.dart';
import 'instagram_models.dart';
import 'instagram_video_view.dart';

/// Full-screen story viewer: swipe (or tap the left / right edge) between
/// the vendor's current stories. Videos play inline when the server sends a
/// playable file, otherwise they open on Instagram.
class InstagramStoryViewer extends StatefulWidget {
  final List<InstagramMedia> stories;
  final int initialIndex;

  const InstagramStoryViewer({
    super.key,
    required this.stories,
    this.initialIndex = 0,
  });

  @override
  State<InstagramStoryViewer> createState() => _InstagramStoryViewerState();
}

class _InstagramStoryViewerState extends State<InstagramStoryViewer> {
  late final PageController _pages;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.stories.length - 1);
    _pages = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int delta) {
    final next = _index + delta;
    if (next < 0) return;
    if (next >= widget.stories.length) {
      Navigator.maybePop(context);
      return;
    }
    _pages.animateToPage(next,
        duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  Widget _story(InstagramMedia story) {
    if (story.isVideo) {
      // Keyed so leaving a page disposes its player.
      return InstagramVideoView(
        key: ValueKey('story-${story.id}'),
        item: story,
        autoPlay: true,
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        AppNetworkImage(
          url: story.image,
          fit: BoxFit.contain,
          placeholderIcon: Icons.camera_alt_outlined,
          placeholderLabel: 'Story unavailable',
        ),
        // Edge taps for previous / next, like Instagram. Videos keep the
        // whole surface for play / pause.
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => _go(-1),
              ),
            ),
            const Spacer(),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => _go(1),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final story = widget.stories[_index];
    final expiry = storyExpiresIn(story.timestamp);
    final white = AppTextStyles.captionMedium.copyWith(color: Colors.white);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              // Progress segments, one per story.
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Row(
                  children: [
                    for (var i = 0; i < widget.stories.length; i++)
                      Expanded(
                        child: Container(
                          height: 3,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: i <= _index ? Colors.white : Colors.white30,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
                child: Row(
                  children: [
                    const Icon(Icons.schedule, size: 15, color: Colors.white),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        [
                          '${_index + 1} of ${widget.stories.length}',
                          if (expiry != null) expiry,
                        ].join('  ·  '),
                        style: white,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.maybePop(context),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: widget.stories.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (_, i) => _story(widget.stories[i]),
                ),
              ),
              if (story.permalink != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          openInstagramLink(context, story.permalink),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: const Text('Open on Instagram'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white54),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        textStyle: AppTextStyles.button,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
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
