import 'package:flutter/material.dart';

import '../../api_services/instagram_api.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/plan_module_lock.dart';
import '../../widgets/app_network_image.dart';
import '../instagram_connect_screen.dart' show InstagramGlyph;
import 'instagram_feeds.dart';
import 'instagram_media_tile.dart';
import 'instagram_models.dart';
import 'instagram_states.dart';

/// The website's `InstagramAccountTab`, as a card instead of a table row.
///
/// Shows the live profile from `/instagram/profile` over the saved connection
/// (the saved picture link expires on Instagram's side). If the profile
/// cannot be fetched the saved details stay, exactly as on the website.
/// Pull to refresh re-reads the connection and the profile with `refresh=1`.
class InstagramAccountTab extends StatefulWidget {
  final InstagramApi api;
  final String token;
  final Map<String, dynamic> connection;

  /// Silent re-read of `/instagram/` (keeps the dashboard on failure).
  final Future<void> Function() onRefreshConnection;

  /// The screen's existing connect flow (browser + re-check on resume).
  final VoidCallback onReconnect;
  final bool reconnecting;

  /// The screen's existing disconnect, confirm dialog included.
  final Future<void> Function() onDisconnect;
  final InstagramLockedCallback onLocked;

  const InstagramAccountTab({
    super.key,
    required this.api,
    required this.token,
    required this.connection,
    required this.onRefreshConnection,
    required this.onReconnect,
    required this.onDisconnect,
    required this.onLocked,
    this.reconnecting = false,
  });

  @override
  State<InstagramAccountTab> createState() => _InstagramAccountTabState();
}

class _InstagramAccountTabState extends State<InstagramAccountTab>
    with AutomaticKeepAliveClientMixin {
  Map<String, dynamic>? _profile;
  bool _disconnecting = false;

  /// Warn this long before the token runs out (the website only flags it
  /// once it has expired; a phone gets a heads-up as well).
  static const Duration _expiringWindow = Duration(days: 7);

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile({bool refresh = false}) async {
    try {
      final profile =
          await widget.api.getProfile(token: widget.token, refresh: refresh);
      if (!mounted) return;
      setState(() => _profile = profile);
    } on PlanModuleLockedException catch (e) {
      if (!mounted) return;
      widget.onLocked(e);
    } catch (_) {
      // Keep the saved connection details, as the website does.
    }
  }

  Future<void> _refresh() async {
    await Future.wait([
      widget.onRefreshConnection(),
      _loadProfile(refresh: true),
    ]);
  }

  Future<void> _disconnect() async {
    setState(() => _disconnecting = true);
    await widget.onDisconnect();
    if (!mounted) return;
    setState(() => _disconnecting = false);
  }

  String? _field(String key) =>
      instagramString(_profile?[key]) ?? instagramString(widget.connection[key]);

  Widget _avatar(String? picture) {
    const size = 84.0;
    if (picture == null) return const InstagramGlyph(size: size);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.surface,
        boxShadow: [BoxShadow(color: AppColors.border, blurRadius: 0, spreadRadius: 1)],
      ),
      child: ClipOval(
        child: AppNetworkImage(
          url: picture,
          width: size,
          height: size,
          placeholderIcon: Icons.person_outline,
        ),
      ),
    );
  }

  Widget _chip(String text, Color fg, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text, style: AppTextStyles.label.copyWith(color: fg)),
    );
  }

  Widget _count(String label, int value) {
    return Expanded(
      child: Column(
        children: [
          Text(formatInstagramCount(value), style: AppTextStyles.statValue),
          const SizedBox(height: 2),
          Text(label.toUpperCase(), style: AppTextStyles.statLabel),
        ],
      ),
    );
  }

  Widget _tokenNotice({required bool expired, DateTime? expiresAt}) {
    final color = expired ? AppColors.error : AppColors.warning;
    final tint = expired ? AppColors.errorTint : AppColors.warningTint;
    final text = expired
        ? 'Instagram access has expired. Reconnect to keep your posts and '
            'stories updating.'
        : 'Instagram access expires on ${formatInstagramDate(expiresAt)}. '
            'Reconnect to keep your posts and stories updating.';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(expired ? Icons.link_off : Icons.schedule, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: AppTextStyles.body)),
          const SizedBox(width: 8),
          InstagramReconnectButton(
            onPressed: widget.onReconnect,
            busy: widget.reconnecting,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final username = _field('username');
    final name = _field('name');
    final accountType = _field('account_type');
    final picture = _field('profile_picture_url');

    final expiresAt = parseInstagramDate(widget.connection['token_expires_at']);
    final now = DateTime.now();
    final isExpired = expiresAt != null && expiresAt.isBefore(now);
    final isExpiring = !isExpired &&
        expiresAt != null &&
        expiresAt.difference(now) < _expiringWindow;

    final profileUrl = username == null
        ? null
        : 'https://www.instagram.com/${Uri.encodeComponent(username)}/';

    // Shown only when the server includes them; the website does not.
    final followers = instagramInt(_profile?['followers_count']);
    final follows = instagramInt(_profile?['follows_count']);
    final mediaCount = instagramInt(_profile?['media_count']);
    final hasCounts =
        followers != null || follows != null || mediaCount != null;

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
            16, 16, 16, 24 + MediaQuery.of(context).padding.bottom),
        children: [
          Text(
            'The Instagram professional account linked to your HappyWedz '
            'storefront.',
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: 14),
          if (isExpired || isExpiring)
            _tokenNotice(expired: isExpired, expiresAt: expiresAt),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                _avatar(picture),
                const SizedBox(height: 12),
                Text(
                  name ?? '—',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.h2,
                ),
                const SizedBox(height: 2),
                Text(
                  '@${username ?? 'instagram'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySecondary,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    isExpired
                        ? _chip('Expired', AppColors.error, AppColors.errorTint)
                        : _chip(
                            'Active', AppColors.success, AppColors.successTint),
                    if (accountType != null)
                      _chip(accountType, AppColors.primary,
                          AppColors.primaryTint),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  isExpired ? 'Needs reconnect' : 'Connected',
                  style: AppTextStyles.caption,
                ),
                if (hasCounts) ...[
                  const SizedBox(height: 16),
                  const Divider(height: 1, color: AppColors.divider),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (mediaCount != null) _count('Posts', mediaCount),
                      if (followers != null) _count('Followers', followers),
                      if (follows != null) _count('Following', follows),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (profileUrl != null) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => openInstagramLink(context, profileUrl),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('View on Instagram'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.borderStrong),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  textStyle: AppTextStyles.button,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _disconnecting ? null : _disconnect,
              icon: _disconnecting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppColors.error),
                    )
                  : const Icon(Icons.link_off, size: 18),
              label: const Text('Disconnect'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: BorderSide(color: AppColors.error.withValues(alpha: 0.4)),
                padding: const EdgeInsets.symmetric(vertical: 13),
                textStyle: AppTextStyles.button,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
