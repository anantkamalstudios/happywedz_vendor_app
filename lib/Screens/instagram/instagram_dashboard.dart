import 'package:flutter/material.dart';

import '../../api_services/instagram_api.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/common_app_bar.dart';
import '../../utils/plan_module_lock.dart';
import 'instagram_account_tab.dart';
import 'instagram_feeds.dart';
import 'instagram_media_tab.dart';
import 'instagram_stories_tab.dart';

/// The connected vendor's Instagram dashboard — the website's
/// `InstagramPage`: Account | Posts | Reels | Stories.
///
/// [InstagramConnectScreen] stays the entry point and owns the connection,
/// the connect (browser) flow and disconnect; it shows this widget only while
/// an account is connected. Posts and Reels share one media feed, as on the
/// website, so switching between them does not refetch.
class InstagramDashboard extends StatefulWidget {
  final InstagramApi api;
  final String token;
  final Map<String, dynamic> connection;

  /// Re-reads `/instagram/` without blanking the dashboard.
  final Future<void> Function() onRefreshConnection;

  /// Runs the existing connect flow — used for Reconnect.
  final VoidCallback onConnect;
  final bool connecting;

  /// Existing disconnect (confirm dialog included).
  final Future<void> Function() onDisconnect;
  final InstagramLockedCallback onLocked;

  const InstagramDashboard({
    super.key,
    required this.api,
    required this.token,
    required this.connection,
    required this.onRefreshConnection,
    required this.onConnect,
    required this.connecting,
    required this.onDisconnect,
    required this.onLocked,
  });

  @override
  State<InstagramDashboard> createState() => _InstagramDashboardState();
}

class _InstagramDashboardState extends State<InstagramDashboard>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  late final InstagramMediaFeed _media;
  late final InstagramStoriesFeed _stories;

  static const _tabLabels = ['Account', 'Posts', 'Reels', 'Stories'];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: _tabLabels.length, vsync: this)
      ..addListener(_onTab);
    _media = InstagramMediaFeed(
        api: widget.api, token: widget.token, onLocked: _locked);
    _stories = InstagramStoriesFeed(
        api: widget.api, token: widget.token, onLocked: _locked);
  }

  void _locked(PlanModuleLockedException e) {
    if (!mounted) return;
    widget.onLocked(e);
  }

  void _onTab() {
    if (!_tabs.indexIsChanging && mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant InstagramDashboard old) {
    super.didUpdateWidget(old);
    // A fresh connection (e.g. after Reconnect) may have a new token on the
    // server: feeds that stopped on INSTAGRAM_RECONNECT start over, and
    // their tabs reload by themselves.
    if (!identical(old.connection, widget.connection)) {
      if (_media.error?.reconnect == true) _media.reset();
      if (_stories.error?.reconnect == true) _stories.reset();
    }
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTab);
    _tabs.dispose();
    _media.dispose();
    _stories.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CommonAppBar(
        title: 'Instagram',
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: AppColors.textOnPrimary,
          indicatorWeight: 3,
          labelColor: AppColors.textOnPrimary,
          unselectedLabelColor: AppColors.textOnPrimary.withValues(alpha: 0.7),
          labelStyle: AppTextStyles.buttonSmall,
          unselectedLabelStyle: AppTextStyles.buttonSmall
              .copyWith(fontWeight: FontWeight.w500),
          labelPadding: const EdgeInsets.symmetric(horizontal: 4),
          tabs: [for (final t in _tabLabels) Tab(text: t)],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          InstagramAccountTab(
            api: widget.api,
            token: widget.token,
            connection: widget.connection,
            onRefreshConnection: widget.onRefreshConnection,
            onReconnect: widget.onConnect,
            reconnecting: widget.connecting,
            onDisconnect: widget.onDisconnect,
            onLocked: _locked,
          ),
          InstagramMediaTab(
            kind: InstagramMediaKind.posts,
            feed: _media,
            onReconnect: widget.onConnect,
            reconnecting: widget.connecting,
            active: _tabs.index == 1,
          ),
          InstagramMediaTab(
            kind: InstagramMediaKind.reels,
            feed: _media,
            onReconnect: widget.onConnect,
            reconnecting: widget.connecting,
            active: _tabs.index == 2,
          ),
          InstagramStoriesTab(
            feed: _stories,
            onReconnect: widget.onConnect,
            reconnecting: widget.connecting,
          ),
        ],
      ),
    );
  }
}
