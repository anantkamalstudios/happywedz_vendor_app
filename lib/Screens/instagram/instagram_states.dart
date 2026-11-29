import 'package:flutter/material.dart';

import '../../api_services/instagram_api.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/app_shimmer.dart';
import '../instagram_connect_screen.dart' show InstagramGlyph;

/// The app's versions of the website's `InstagramStates.jsx`.

/// Loading: a shimmering 3-column grid shaped like the tiles it stands in for.
class InstagramGridShimmer extends StatelessWidget {
  final bool portrait;
  final int itemCount;

  const InstagramGridShimmer({
    super.key,
    this.portrait = false,
    this.itemCount = 12,
  });

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(2),
        itemCount: itemCount,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 2,
          mainAxisSpacing: 2,
          childAspectRatio: portrait ? 9 / 16 : 1,
        ),
        itemBuilder: (_, __) => const ShimmerBox(height: double.infinity, radius: 0),
      ),
    );
  }
}

/// The website's `EmptyState`: optional icon, title, text and action.
class InstagramEmptyState extends StatelessWidget {
  final Widget? icon;
  final String title;
  final String? text;
  final Widget? action;

  const InstagramEmptyState({
    super.key,
    this.icon,
    required this.title,
    this.text,
    this.action,
  });

  /// The Instagram mark, as the website's `<FaInstagram />` empty-state icon.
  static const Widget glyph = InstagramGlyph(size: 44);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[icon!, const SizedBox(height: 14)],
          Text(title, textAlign: TextAlign.center, style: AppTextStyles.h3),
          if (text != null) ...[
            const SizedBox(height: 6),
            Text(text!,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySecondary),
          ],
          if (action != null) ...[const SizedBox(height: 18), action!],
        ],
      ),
    );
  }
}

/// The website's `FeedErrorBanner`: the server's message, then Reconnect when
/// the token is invalid/expired (`INSTAGRAM_RECONNECT`), otherwise Try again.
class InstagramFeedErrorBanner extends StatelessWidget {
  final InstagramApiException error;
  final VoidCallback onRetry;
  final VoidCallback onReconnect;
  final bool reconnecting;

  const InstagramFeedErrorBanner({
    super.key,
    required this.error,
    required this.onRetry,
    required this.onReconnect,
    this.reconnecting = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: error.reconnect ? AppColors.warningTint : AppColors.errorTint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: (error.reconnect ? AppColors.warning : AppColors.error)
              .withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Icon(
            error.reconnect ? Icons.link_off : Icons.error_outline,
            size: 20,
            color: error.reconnect ? AppColors.warning : AppColors.error,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(error.message, style: AppTextStyles.body)),
          const SizedBox(width: 8),
          error.reconnect
              ? InstagramReconnectButton(
                  onPressed: onReconnect, busy: reconnecting)
              : TextButton(
                  onPressed: onRetry,
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary),
                  child: const Text('Try again'),
                ),
        ],
      ),
    );
  }
}

/// Primary "Reconnect" button; runs the screen's existing connect flow.
class InstagramReconnectButton extends StatelessWidget {
  final VoidCallback onPressed;
  final bool busy;

  const InstagramReconnectButton({
    super.key,
    required this.onPressed,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: busy ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: AppTextStyles.buttonSmall,
      ),
      child: busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: AppColors.textOnPrimary),
            )
          : const Text('Reconnect'),
    );
  }
}
