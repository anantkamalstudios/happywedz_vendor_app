import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import 'instagram_feeds.dart';
import 'instagram_media_tile.dart';
import 'instagram_models.dart';
import 'instagram_states.dart';
import 'instagram_story_viewer.dart';

/// The website's `InstagramStoriesTab`: the vendor's live stories in a 9:16
/// grid with each one's "Expires in …" note; tap opens the viewer.
class InstagramStoriesTab extends StatefulWidget {
  final InstagramStoriesFeed feed;
  final VoidCallback onReconnect;
  final bool reconnecting;

  const InstagramStoriesTab({
    super.key,
    required this.feed,
    required this.onReconnect,
    this.reconnecting = false,
  });

  @override
  State<InstagramStoriesTab> createState() => _InstagramStoriesTabState();
}

class _InstagramStoriesTabState extends State<InstagramStoriesTab>
    with AutomaticKeepAliveClientMixin {
  InstagramStoriesFeed get feed => widget.feed;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    feed.addListener(_onFeed);
    _maybeAutoLoad();
  }

  @override
  void didUpdateWidget(covariant InstagramStoriesTab old) {
    super.didUpdateWidget(old);
    if (old.feed != widget.feed) {
      old.feed.removeListener(_onFeed);
      widget.feed.addListener(_onFeed);
      _maybeAutoLoad();
    }
  }

  @override
  void dispose() {
    feed.removeListener(_onFeed);
    super.dispose();
  }

  void _onFeed() {
    if (!mounted) return;
    setState(() {});
    _maybeAutoLoad();
  }

  /// Load once when nothing is loaded, loading or failed (the website's
  /// `useEffect`), so a reset after reconnecting reloads by itself.
  void _maybeAutoLoad() {
    if (!feed.loaded && !feed.loading && feed.error == null) {
      scheduleMicrotask(() {
        if (mounted && !feed.loaded && !feed.loading && feed.error == null) {
          feed.load();
        }
      });
    }
  }

  void _open(int index) {
    final stories = List<InstagramMedia>.of(feed.items);
    if (stories.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) =>
            InstagramStoryViewer(stories: stories, initialIndex: index),
      ),
    );
  }

  List<Widget> _listSlivers() {
    if (feed.loading && !feed.loaded) {
      return const [
        SliverToBoxAdapter(
            child: InstagramGridShimmer(portrait: true, itemCount: 6)),
      ];
    }
    if (!feed.loaded) return const [];
    final items = feed.items;
    if (items.isEmpty) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: InstagramEmptyState(
              icon: InstagramEmptyState.glyph,
              title: 'No active stories',
              text: 'Stories you share on Instagram appear here for 24 hours. '
                  'Just posted one? Pull down to refresh.',
            ),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 2,
            mainAxisSpacing: 2,
            childAspectRatio: 9 / 16,
          ),
          delegate: SliverChildBuilderDelegate(
            (_, i) => InstagramMediaTile(
              key: ValueKey(items[i].id),
              item: items[i],
              footer: storyExpiresIn(items[i].timestamp),
              onTap: () => _open(i),
            ),
            childCount: items.length,
          ),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final error = feed.error;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Row(
            children: [
              const Icon(Icons.schedule,
                  size: 16, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Stories stay visible on Instagram for 24 hours.',
                  style: AppTextStyles.caption,
                ),
              ),
            ],
          ),
        ),
        if (error != null)
          InstagramFeedErrorBanner(
            error: error,
            onRetry: () => feed.load(),
            onReconnect: widget.onReconnect,
            reconnecting: widget.reconnecting,
          ),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => feed.load(refresh: true),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                ..._listSlivers(),
                SliverToBoxAdapter(
                  child: SizedBox(
                      height: 16 + MediaQuery.of(context).padding.bottom),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
