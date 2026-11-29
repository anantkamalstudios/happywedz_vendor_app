import 'package:intl/intl.dart';

/// One Instagram post, reel or story as the server sends it.
///
/// The website reads the server's normalised item:
///   {id, type, productType, image, caption, permalink, likes, comments, timestamp}
/// where `type` is IMAGE / VIDEO / CAROUSEL_ALBUM, `productType` is REELS for
/// reels, `image` is already the thumbnail for videos, and `likes` /
/// `comments` are null when Instagram hides them. Those names are read first;
/// the raw Graph API names (`media_type`, `media_product_type`, `media_url`,
/// `thumbnail_url`, `like_count`, `comments_count`, `children`) are accepted
/// as a fallback so a richer or older payload still renders. Every field is
/// optional — nothing here throws on a missing or oddly typed value.
class InstagramMedia {
  final String id;

  /// IMAGE, VIDEO or CAROUSEL_ALBUM (upper-cased; empty when unknown).
  final String type;

  /// REELS for reels; FEED / STORY / empty otherwise.
  final String productType;

  /// The picture to show: the thumbnail for videos, the media itself otherwise.
  final String? image;

  /// A playable video file, when the server sends one (the website does not
  /// use one — without it videos open on Instagram).
  final String? videoUrl;

  /// Never null: the website calls `caption.toLowerCase()` unguarded.
  final String caption;
  final String? permalink;
  final int? likes;
  final int? comments;
  final DateTime? timestamp;

  /// Carousel slides, when the server includes them.
  final List<InstagramMedia> children;

  const InstagramMedia({
    required this.id,
    required this.type,
    required this.productType,
    required this.image,
    required this.videoUrl,
    required this.caption,
    required this.permalink,
    required this.likes,
    required this.comments,
    required this.timestamp,
    required this.children,
  });

  bool get isVideo => type == 'VIDEO';
  bool get isCarousel => type == 'CAROUSEL_ALBUM';

  /// The website's reels filter, verbatim: `item.productType === "REELS"`.
  bool get isReel => productType == 'REELS';

  factory InstagramMedia.fromJson(Map<String, dynamic> json, {int index = 0}) {
    final type =
        (_str(json['type']) ?? _str(json['media_type']) ?? '').toUpperCase();
    final productType = (_str(json['productType']) ??
            _str(json['product_type']) ??
            _str(json['media_product_type']) ??
            '')
        .toUpperCase();

    final mediaUrl = _url(json['media_url']);
    final isVideo = type == 'VIDEO';
    final image = _url(json['image']) ??
        _url(json['thumbnail_url']) ??
        _url(json['thumbnail']) ??
        (isVideo ? null : mediaUrl);
    final videoUrl = _url(json['videoUrl']) ??
        _url(json['video_url']) ??
        _url(json['video']) ??
        (isVideo ? mediaUrl : null);

    return InstagramMedia(
      id: _str(json['id']) ?? 'media-$index',
      type: type,
      productType: productType,
      image: image,
      videoUrl: videoUrl,
      caption: _str(json['caption']) ?? '',
      permalink: _url(json['permalink']),
      likes: _int(json['likes'] ?? json['like_count']),
      comments: _int(json['comments'] ?? json['comments_count']),
      timestamp: _date(json['timestamp']),
      children: _children(json['children']),
    );
  }

  /// Parses a list from the server, skipping anything that is not an object.
  static List<InstagramMedia> listFrom(dynamic raw) {
    if (raw is! List) return const [];
    final out = <InstagramMedia>[];
    for (var i = 0; i < raw.length; i++) {
      final item = raw[i];
      if (item is Map) {
        out.add(InstagramMedia.fromJson(Map<String, dynamic>.from(item),
            index: i));
      }
    }
    return out;
  }

  static List<InstagramMedia> _children(dynamic raw) {
    // Graph API shape is {data: [...]}; a flattened list is accepted too.
    final list = raw is Map ? raw['data'] : raw;
    return listFrom(list);
  }

  /// Up to three distinct hashtags, upper-cased — the website's card tags.
  List<String> get hashtags {
    final seen = <String>{};
    for (final m in RegExp(r'#[\p{L}\p{N}_]+', unicode: true)
        .allMatches(caption)) {
      seen.add(m.group(0)!.toUpperCase());
      if (seen.length == 3) break;
    }
    return seen.toList();
  }
}

/// Server values arrive as strings, numbers or null; read them defensively.
String? _str(dynamic v) {
  if (v == null) return null;
  final s = v.toString().trim();
  return (s.isEmpty || s == 'null' || s == 'undefined') ? null : s;
}

String? _url(dynamic v) {
  final s = _str(v);
  if (s == null) return null;
  final uri = Uri.tryParse(s);
  return (uri != null && uri.hasScheme && uri.host.isNotEmpty) ? s : null;
}

int? _int(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

/// ISO strings, or epoch seconds / milliseconds.
DateTime? _date(dynamic v) {
  if (v == null) return null;
  if (v is num) {
    final ms = v > 1e12 ? v.toInt() : (v * 1000).toInt();
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }
  final s = v.toString();
  final n = num.tryParse(s);
  if (n != null) return _date(n);
  return DateTime.tryParse(s)?.toLocal();
}

/// Public parse helper for other Instagram files (e.g. `token_expires_at`).
DateTime? parseInstagramDate(dynamic v) => _date(v);

/// Non-empty string or null — for profile / connection fields.
String? instagramString(dynamic v) => _str(v);

/// Integer or null — for profile counts.
int? instagramInt(dynamic v) => _int(v);

/// The website's `formatMediaDate` (en-IN, "5 Nov 2026").
String formatInstagramDate(DateTime? date) =>
    date == null ? '' : DateFormat('d MMM yyyy').format(date.toLocal());

/// The website's `formatCount` (en-IN grouping, "1,23,456").
String formatInstagramCount(int n) =>
    NumberFormat.decimalPattern('en_IN').format(n);

/// The website's stories `expiresIn`: stories live 24 hours from `timestamp`.
String? storyExpiresIn(DateTime? timestamp) {
  if (timestamp == null) return null;
  final minutesLeft = timestamp
      .add(const Duration(hours: 24))
      .difference(DateTime.now())
      .inMinutes;
  if (minutesLeft <= 0) return 'Expiring now';
  if (minutesLeft < 60) return 'Expires in ${minutesLeft}m';
  return 'Expires in ${minutesLeft ~/ 60}h';
}
