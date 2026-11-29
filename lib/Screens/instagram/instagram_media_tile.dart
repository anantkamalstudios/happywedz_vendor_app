import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/app_network_image.dart';
import 'instagram_models.dart';

/// Opens an Instagram link in the Instagram app / browser, outside this app.
Future<void> openInstagramLink(BuildContext context, String? url) async {
  final uri = url == null ? null : Uri.tryParse(url);
  var opened = false;
  if (uri != null) {
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
  }
  if (!context.mounted || opened) return;
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Could not open Instagram.')),
  );
}

/// A square (posts) or 9:16 (reels, stories) tile in the 3-column grid —
/// the mobile version of the website's `InstagramMediaCard`. The caption,
/// stats and date move to the detail screen; the tile keeps the picture and
/// the website's type badge.
class InstagramMediaTile extends StatelessWidget {
  final InstagramMedia item;
  final VoidCallback onTap;

  /// Optional strip along the bottom (the stories' expiry note).
  final String? footer;

  const InstagramMediaTile({
    super.key,
    required this.item,
    required this.onTap,
    this.footer,
  });

  IconData? get _badge {
    if (item.isCarousel) return Icons.collections_outlined;
    if (item.isReel) return Icons.slow_motion_video;
    if (item.isVideo) return Icons.play_arrow_rounded;
    return null;
  }

  String get _semantic {
    if (item.isCarousel) return 'Carousel';
    if (item.isReel) return 'Reel';
    if (item.isVideo) return 'Video';
    return 'Photo';
  }

  @override
  Widget build(BuildContext context) {
    final badge = _badge;
    return Semantics(
      button: true,
      label: _semantic,
      child: Material(
        color: AppColors.shimmerBase,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AppNetworkImage(
                url: item.image,
                placeholderIcon: Icons.camera_alt_outlined,
              ),
              if (badge != null)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Icon(
                    badge,
                    size: 20,
                    color: Colors.white,
                    shadows: const [
                      Shadow(color: Colors.black54, blurRadius: 6),
                    ],
                  ),
                ),
              if (footer != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(6, 14, 6, 6),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black54],
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.schedule,
                            size: 12, color: Colors.white),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            footer!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelSmall
                                .copyWith(color: Colors.white),
                          ),
                        ),
                      ],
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
