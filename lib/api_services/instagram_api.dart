import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:happy_weds_vendors/utils/api_config.dart';
import '../utils/plan_module_lock.dart';

/// The vendor's Instagram connection, mirroring the website's `instagramApi`.
///
/// Every route is under `/instagram` and needs the bearer token:
///   GET    /instagram/           → {connected, connection}
///   GET    /instagram/auth-url   → {url}
///   GET    /instagram/profile    → {profile}
///   GET    /instagram/posts      → {posts, nextCursor}   (?after=…&refresh=1)
///   GET    /instagram/stories    → {stories}
///   DELETE /instagram/           → disconnect
///
/// The feed calls send exactly what the website's `feedParams` sends: the
/// `after` cursor only when there is one, and `refresh=1` only when the vendor
/// asked for a refresh (it skips the server's short feed cache).
///
/// A vendor whose plan lacks Instagram gets 403 PLAN_MODULE_LOCKED on all of
/// them; every method throws [PlanModuleLockedException] for that.
class InstagramApi {
  final String baseUrl = ApiConfig.baseUrl;

  static const Duration _timeout = Duration(seconds: 30);

  Map<String, String> _headers(String token) => {
        "Accept": "application/json",
        "Authorization": "Bearer $token",
      };

  /// The connected account, or null when there is none.
  ///
  /// The server answers `{connected: false}` with no `connection`, so an
  /// absent account is a normal result rather than an error. A failed request
  /// also gives null; use [fetchConnection] to tell the two apart.
  Future<Map<String, dynamic>?> getConnection({required String token}) async {
    try {
      return await fetchConnection(token: token);
    } on PlanModuleLockedException {
      rethrow;
    } catch (e) {
      debugPrint("❌ Instagram getConnection error: $e");
      return null;
    }
  }

  /// Like [getConnection], but a failed request throws [InstagramApiException]
  /// instead of looking like "not connected". The dashboard's silent refresh
  /// uses it so that, as on the website, a failure keeps the current state.
  Future<Map<String, dynamic>?> fetchConnection({required String token}) async {
    final http.Response res;
    try {
      res = await http
          .get(Uri.parse("$baseUrl/instagram/"), headers: _headers(token))
          .timeout(_timeout);
    } catch (e) {
      debugPrint("❌ GET /instagram/ error: $e");
      throw const InstagramApiException(InstagramApiException.defaultMessage);
    }
    throwIfPlanModuleLocked(res);

    if (res.statusCode != 200) {
      debugPrint("GET /instagram/ → ${res.statusCode}");
      throw InstagramApiException.fromResponse(res);
    }

    final data = _decode(res.body);
    if (data == null || data["connected"] != true) return null;

    final connection = data["connection"];
    return connection is Map
        ? Map<String, dynamic>.from(connection)
        : <String, dynamic>{};
  }

  /// The signed Instagram login URL to send the vendor to.
  Future<String?> getAuthUrl({required String token}) async {
    final res = await http.get(
      Uri.parse("$baseUrl/instagram/auth-url"),
      headers: _headers(token),
    );
    throwIfPlanModuleLocked(res);

    if (res.statusCode != 200) {
      debugPrint("GET /instagram/auth-url → ${res.statusCode} ${res.body}");
      return null;
    }

    final data = jsonDecode(res.body);
    final url = (data is Map) ? data["url"]?.toString() : null;
    return (url == null || url.isEmpty) ? null : url;
  }

  /// The live profile `{username, name, account_type, profile_picture_url…}`.
  ///
  /// The saved connection's picture link expires on Instagram's side; this
  /// one is fresh. Throws [InstagramApiException] on failure.
  Future<Map<String, dynamic>> getProfile({
    required String token,
    bool refresh = false,
  }) async {
    final data = await _getFeed(token, "profile", _feedParams({}, refresh));
    final profile = data["profile"];
    return profile is Map ? Map<String, dynamic>.from(profile) : {};
  }

  /// One page of the vendor's media: `{posts: [...], nextCursor}`.
  ///
  /// Mirrors `instagramApi.getPosts(after, {refresh})`: `after` is sent only
  /// when there is a cursor. Throws [InstagramApiException] on failure.
  Future<Map<String, dynamic>> getPosts({
    required String token,
    String? after,
    bool refresh = false,
  }) {
    final params = <String, String>{
      if (after != null && after.isNotEmpty) "after": after,
    };
    return _getFeed(token, "posts", _feedParams(params, refresh));
  }

  /// The vendor's current stories: `{stories: [...]}`.
  /// Throws [InstagramApiException] on failure.
  Future<Map<String, dynamic>> getStories({
    required String token,
    bool refresh = false,
  }) {
    return _getFeed(token, "stories", _feedParams({}, refresh));
  }

  Future<bool> disconnect({required String token}) async {
    try {
      final res = await http.delete(
        Uri.parse("$baseUrl/instagram/"),
        headers: _headers(token),
      );
      throwIfPlanModuleLocked(res);
      return res.statusCode >= 200 && res.statusCode < 300;
    } on PlanModuleLockedException {
      rethrow;
    } catch (e) {
      debugPrint("❌ Instagram disconnect error: $e");
      return false;
    }
  }

  /// The website's `feedParams`: adds `refresh: 1` only when refreshing.
  Map<String, String> _feedParams(Map<String, String> params, bool refresh) =>
      refresh ? {...params, "refresh": "1"} : params;

  Future<Map<String, dynamic>> _getFeed(
    String token,
    String path,
    Map<String, String> params,
  ) async {
    final uri = Uri.parse("$baseUrl/instagram/$path")
        .replace(queryParameters: params.isEmpty ? null : params);

    final http.Response res;
    try {
      res = await http.get(uri, headers: _headers(token)).timeout(_timeout);
    } catch (e) {
      debugPrint("❌ GET /instagram/$path error: $e");
      throw const InstagramApiException(InstagramApiException.defaultMessage);
    }
    throwIfPlanModuleLocked(res);

    if (res.statusCode < 200 || res.statusCode >= 300) {
      debugPrint("GET /instagram/$path → ${res.statusCode} ${res.body}");
      throw InstagramApiException.fromResponse(res);
    }

    final data = _decode(res.body);
    if (data == null) {
      throw const InstagramApiException(InstagramApiException.defaultMessage);
    }
    return data;
  }

  static Map<String, dynamic>? _decode(String body) {
    try {
      final data = jsonDecode(body);
      return data is Map ? Map<String, dynamic>.from(data) : null;
    } on FormatException {
      return null;
    }
  }
}

/// A failed Instagram request, read the way the website's
/// `readInstagramError` reads it: the server's `error` text (or a generic
/// message), and [reconnect] when `code` is `INSTAGRAM_RECONNECT` — the
/// vendor's Instagram token is invalid or expired and only reconnecting helps.
class InstagramApiException implements Exception {
  static const String defaultMessage =
      "Could not load from Instagram. Please try again later.";

  final String message;
  final bool reconnect;
  final int? statusCode;

  const InstagramApiException(
    this.message, {
    this.reconnect = false,
    this.statusCode,
  });

  factory InstagramApiException.fromResponse(http.Response res) {
    String? error;
    String? code;
    try {
      final data = jsonDecode(res.body);
      if (data is Map) {
        final e = data["error"];
        if (e is String && e.trim().isNotEmpty) error = e;
        code = data["code"]?.toString();
      }
    } on FormatException {
      // Not JSON — fall back to the generic message.
    }
    return InstagramApiException(
      error ?? defaultMessage,
      reconnect: code == "INSTAGRAM_RECONNECT",
      statusCode: res.statusCode,
    );
  }

  @override
  String toString() => "InstagramApiException($statusCode): $message";
}
