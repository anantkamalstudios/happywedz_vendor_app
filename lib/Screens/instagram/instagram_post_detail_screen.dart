import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/common_app_bar.dart';
import '../../widgets/app_network_image.dart';
import 'instagram_media_tile.dart';
import 'instagram_models.dart';
import 'instagram_video_view.dart';

/// A single post or reel: media, caption, hashtags, likes, comments, date and
/// "Open on Instagram" — everything the website's card shows, at full size.
class InstagramPostDetailScreen extends StatefulWidget {
  final InstagramMedia item;

  const InstagramPostDetailScreen({super.key, required this.item});

  @override
  State<InstagramPostDetailScreen> createState() =>
      _InstagramPostDetailScreenState();
}

class _InstagramPostDetailScreenState extends State<InstagramPostDetailScreen> {
  int _page = 0;

  InstagramMedia get item => widget.item;

  String get _title {
    if (item.isReel) return 'Reel';
    if (item.isVideo) return 'Video';
    return 'Post';
  }

  Widget _single(InstagramMedia media) {
    if (media.isVideo) return InstagramVideoView(item: media);
    return AppNetworkImage(
      url: media.image,
      fit: BoxFit.contain,
      placeholderIcon: Icons.camera_alt_outlined,
      placeholderLabel: 'Image unavailable',
    );
  }

  Widget _media(double width, double maxHeight) {
    final portrait = item.isReel || item.isVideo;
    final height = (portrait ? width * 16 / 9 : width).clamp(0.0, maxHeight);

    final slides = item.isCarousel && item.children.isNotEmpty
        ? item.children
        : null;

    return Container(
      width: width,
      height: height,
      color: Colors.black,
      child: slides == null
          ? _single(item)
          : Stack(
              children: [
                PageView.builder(
                  itemCount: slides.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (_, i) => _single(slides[i]),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text('${_page + 1}/${slides.length}',
                        style: AppTextStyles.label
                            .copyWith(color: Colors.white)),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 10,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < slides.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _page ? 8 : 6,
                          height: i == _page ? 8 : 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i == _page
                                ? AppColors.primaryLight
                                : Colors.white70,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _stat(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(right: 18),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 5),
          Text(text, style: AppTextStyles.bodyMedium),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final date = formatInstagramDate(item.timestamp);
    final tags = item.hashtags;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CommonAppBar(title: _title),
      body: LayoutBuilder(
        builder: (context, constraints) => ListView(
          padding: EdgeInsets.only(bottom: 24 + mq.padding.bottom),
          children: [
            _media(constraints.maxWidth, constraints.maxHeight * 0.72),
            Container(
              color: AppColors.surface,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    runSpacing: 8,
                    children: [
                      if (item.likes != null)
                        _stat(Icons.favorite_border,
                            formatInstagramCount(item.likes!)),
                      if (item.comments != null)
                        _stat(Icons.mode_comment_outlined,
                            formatInstagramCount(item.comments!)),
                      if (date.isNotEmpty)
                        _stat(Icons.calendar_today_outlined, date),
                    ],
                  ),
                  const SizedBox(height: 12),
                  item.caption.isEmpty
                      ? Text('No caption',
                          style: AppTextStyles.bodySecondary
                              .copyWith(fontStyle: FontStyle.italic))
                      : SelectableText(item.caption, style: AppTextStyles.body),
                  if (tags.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final tag in tags)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.primaryTint,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(tag,
                                style: AppTextStyles.labelSmall
                                    .copyWith(color: AppColors.primary)),
                          ),
                      ],
                    ),
                  ],
                  if (item.permalink != null) ...[
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () =>
                            openInstagramLink(context, item.permalink),
                        icon: const Icon(Icons.open_in_new, size: 18),
                        label: const Text('Open on Instagram'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.textOnPrimary,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          textStyle: AppTextStyles.button,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
