import 'package:flutter/foundation.dart';

import '../../api_services/instagram_api.dart';
import '../../utils/plan_module_lock.dart';
import 'instagram_models.dart';

/// Called when the server says Instagram is not in the vendor's plan.
typedef InstagramLockedCallback = void Function(PlanModuleLockedException e);

/// Turns any thrown error into the website's `{reconnect, message}` shape.
InstagramApiException readInstagramError(Object e) {
  if (e is InstagramApiException) return e;
  if (e is PlanModuleLockedException) {
    return InstagramApiException(
        e.message ?? 'Instagram is not part of your current plan.');
  }
  return const InstagramApiException(InstagramApiException.defaultMessage);
}

/// Base for the two feeds: guards against notifying after dispose and
/// against a stale response landing after a reset or a newer load.
abstract class _InstagramFeed extends ChangeNotifier {
  final InstagramApi api;
  final String token;
  final InstagramLockedCallback? onLocked;

  _InstagramFeed({required this.api, required this.token, this.onLocked});

  bool _disposed = false;

  /// Bumped by every load/reset; a response from an older generation is
  /// dropped.
  int _generation = 0;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _reportLocked(Object e) {
    if (e is PlanModuleLockedException && !_disposed) onLocked?.call(e);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// The website's `useInstagramMedia`.
///
/// Posts and reels come from the same Instagram media list, so both tabs
/// share one instance and switching between them does not refetch.
class InstagramMediaFeed extends _InstagramFeed {
  InstagramMediaFeed({required super.api, required super.token, super.onLocked});

  List<InstagramMedia> items = const [];
  String? nextCursor;
  bool loaded = false;
  bool loading = false;
  bool loadingMore = false;
  bool moreFailed = false;
  InstagramApiException? error;

  Future<void> load({bool refresh = false}) async {
    final gen = ++_generation;
    loading = true;
    loadingMore = false;
    error = null;
    moreFailed = false;
    _notify();
    try {
      final data = await api.getPosts(token: token, refresh: refresh);
      if (_disposed || gen != _generation) return;
      items = InstagramMedia.listFrom(data['posts']);
      nextCursor = instagramString(data['nextCursor']);
      loaded = true;
    } catch (e) {
      if (_disposed || gen != _generation) return;
      _reportLocked(e);
      error = readInstagramError(e);
    }
    loading = false;
    _notify();
  }

  Future<void> loadMore() async {
    final cursor = nextCursor;
    if (cursor == null || loadingMore || loading) return;
    final gen = _generation;
    loadingMore = true;
    moreFailed = false;
    _notify();
    try {
      // As on the website, paging never sends the refresh flag.
      final data = await api.getPosts(token: token, after: cursor);
      if (_disposed || gen != _generation) return;
      final more = InstagramMedia.listFrom(data['posts']);
      // A page can repeat an item after a refresh; keep ids unique.
      final seen = items.map((m) => m.id).toSet();
      items = [...items, ...more.where((m) => seen.add(m.id))];
      nextCursor = instagramString(data['nextCursor']);
    } catch (e) {
      if (_disposed || gen != _generation) return;
      _reportLocked(e);
      final readable = readInstagramError(e);
      if (readable.reconnect || e is PlanModuleLockedException) {
        error = readable;
      }
      moreFailed = true;
    }
    loadingMore = false;
    _notify();
  }

  void reset() {
    _generation++;
    items = const [];
    nextCursor = null;
    loaded = false;
    loading = false;
    loadingMore = false;
    error = null;
    moreFailed = false;
    _notify();
  }
}

/// The website's `useInstagramStories`.
class InstagramStoriesFeed extends _InstagramFeed {
  InstagramStoriesFeed(
      {required super.api, required super.token, super.onLocked});

  List<InstagramMedia> items = const [];
  bool loaded = false;
  bool loading = false;
  InstagramApiException? error;

  Future<void> load({bool refresh = false}) async {
    final gen = ++_generation;
    loading = true;
    error = null;
    _notify();
    try {
      final data = await api.getStories(token: token, refresh: refresh);
      if (_disposed || gen != _generation) return;
      items = InstagramMedia.listFrom(data['stories']);
      loaded = true;
    } catch (e) {
      if (_disposed || gen != _generation) return;
      _reportLocked(e);
      error = readInstagramError(e);
    }
    loading = false;
    _notify();
  }

  void reset() {
    _generation++;
    items = const [];
    loaded = false;
    loading = false;
    error = null;
    _notify();
  }
}
