import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import 'instagram_feeds.dart';
import 'instagram_media_tile.dart';
import 'instagram_models.dart';
import 'instagram_post_detail_screen.dart';
import 'instagram_states.dart';

/// Which slice of the shared media list a tab shows — the website's `KINDS`.
enum InstagramMediaKind {
  posts(
    label: 'posts',
    portrait: false,
    emptyTitle: 'No posts yet',
    emptyText: 'Photos and carousels you share on Instagram will appear here.',
  ),
  reels(
    label: 'reels',
    portrait: true,
    emptyTitle: 'No reels yet',
    emptyText: 'Reels you share on Instagram will appear here.',
  );

  final String label;
  final bool portrait;
  final String emptyTitle;
  final String emptyText;

  const InstagramMediaKind({
    required this.label,
    required this.portrait,
    required this.emptyTitle,
    required this.emptyText,
  });

  /// The website's filters, verbatim: posts are everything that is not
  /// `productType === "REELS"`; reels are exactly that.
  bool matches(InstagramMedia item) =>
      this == InstagramMediaKind.reels ? item.isReel : !item.isReel;
}

/// The website's `InstagramMediaTab`: caption search, the grid, infinite
/// scroll on the `after` cursor and refresh (pull down here, the Refresh
/// button there — both send `refresh=1`).
class InstagramMediaTab extends StatefulWidget {
  final InstagramMediaKind kind;
  final InstagramMediaFeed feed;
  final VoidCallback onReconnect;
  final bool reconnecting;

  /// Whether this tab is the one on screen. Posts and reels share one feed
  /// and both stay alive, so only the visible tab may page the feed (the
  /// website mounts only the active tab).
  final bool active;

  const InstagramMediaTab({
    super.key,
    required this.kind,
    required this.feed,
    required this.onReconnect,
    this.reconnecting = false,
    this.active = true,
  });

  @override
  State<InstagramMediaTab> createState() => _InstagramMediaTabState();
}

class _InstagramMediaTabState extends State<InstagramMediaTab>
    with AutomaticKeepAliveClientMixin {
  final _scroll = ScrollController();
  final _search = TextEditingController();
  String _query = '';

  /// How close to the end (px) the next page starts loading — the website's
  /// IntersectionObserver `rootMargin: 400px`.
  static const double _preload = 400;

  InstagramMediaFeed get feed => widget.feed;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    feed.addListener(_onFeed);
    _scroll.addListener(_maybeLoadMore);
    _maybeAutoLoad();
  }

  @override
  void didUpdateWidget(covariant InstagramMediaTab old) {
    super.didUpdateWidget(old);
    if (old.feed != widget.feed) {
      old.feed.removeListener(_onFeed);
      widget.feed.addListener(_onFeed);
      _maybeAutoLoad();
    }
    if (widget.active && !old.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadMore());
    }
  }

  @override
  void dispose() {
    feed.removeListener(_onFeed);
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _onFeed() {
    if (!mounted) return;
    setState(() {});
    _maybeAutoLoad();
    // Keep loading pages while the end of the list is on screen; this also
    // fills the tab when a page is mostly the other kind (posts vs reels).
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadMore());
  }

  /// The website's `useEffect`: load once when nothing is loaded, loading or
  /// failed. A reset (e.g. after reconnecting) therefore reloads by itself.
  void _maybeAutoLoad() {
    if (!feed.loaded && !feed.loading && feed.error == null) {
      scheduleMicrotask(() {
        if (mounted && !feed.loaded && !feed.loading && feed.error == null) {
          feed.load();
        }
      });
    }
  }

  void _maybeLoadMore() {
    if (!mounted || !widget.active || !_scroll.hasClients) return;
    if (feed.nextCursor == null ||
        feed.moreFailed ||
        feed.error != null ||
        feed.loading ||
        feed.loadingMore) {
      return;
    }
    if (_scroll.position.extentAfter < _preload) feed.loadMore();
  }

  List<InstagramMedia> get _visible {
    final q = _query.trim().toLowerCase();
    return feed.items
        .where(widget.kind.matches)
        .where((item) => q.isEmpty || item.caption.toLowerCase().contains(q))
        .toList();
  }

  void _open(InstagramMedia item) {
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => InstagramPostDetailScreen(item: item)),
    );
  }

  Widget _searchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: TextField(
        controller: _search,
        onChanged: (v) => setState(() => _query = v),
        textInputAction: TextInputAction.search,
        style: AppTextStyles.input,
        decoration: InputDecoration(
          hintText: 'Search by caption...',
          hintStyle: AppTextStyles.hint,
          prefixIcon:
              const Icon(Icons.search, color: AppColors.textTertiary),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear',
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () {
                    _search.clear();
                    setState(() => _query = '');
                  },
                ),
          filled: true,
          fillColor: AppColors.surface,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.primary),
          ),
        ),
      ),
    );
  }

  List<Widget> _listSlivers(List<InstagramMedia> visible) {
    if (feed.loading && !feed.loaded) {
      return [
        SliverToBoxAdapter(
            child: InstagramGridShimmer(portrait: widget.kind.portrait)),
      ];
    }
    if (visible.isNotEmpty) {
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 2,
              mainAxisSpacing: 2,
              childAspectRatio: widget.kind.portrait ? 9 / 16 : 1,
            ),
            delegate: SliverChildBuilderDelegate(
              (_, i) => InstagramMediaTile(
                key: ValueKey(visible[i].id),
                item: visible[i],
                onTap: () => _open(visible[i]),
              ),
              childCount: visible.length,
            ),
          ),
        ),
      ];
    }
    // More pages may still hold matches — keep paging instead of "empty".
    if (!feed.loaded || feed.nextCursor != null) return const [];

    final q = _query.trim();
    return [
      SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: q.isNotEmpty
              ? InstagramEmptyState(
                  title: 'No matches',
                  text: 'Nothing in your ${widget.kind.label} mentions "$q".',
                )
              : InstagramEmptyState(
                  icon: InstagramEmptyState.glyph,
                  title: widget.kind.emptyTitle,
                  text: '${widget.kind.emptyText} '
                      'Just shared something? Pull down to refresh.',
                ),
        ),
      ),
    ];
  }

  Widget _footer() {
    if (feed.nextCursor == null || feed.error != null) {
      return const SizedBox(height: 16);
    }
    return SizedBox(
      height: 72,
      child: Center(
        child: feed.moreFailed
            ? OutlinedButton(
                onPressed: feed.loadMore,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.borderStrong),
                ),
                child: const Text('Load more'),
              )
            : feed.loadingMore
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: AppColors.primary),
                  )
                : const SizedBox.shrink(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final visible = _visible;
    final error = feed.error;

    return Column(
      children: [
        _searchField(),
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
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                ..._listSlivers(visible),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(
                        bottom: MediaQuery.of(context).padding.bottom),
                    child: _footer(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
