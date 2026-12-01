import 'recent_search_cookie_stub.dart'
    if (dart.library.js_interop) 'recent_search_cookie_web.dart' as impl;

/// Stores recent searches locally (browser cookies on Web, in-memory fallback elsewhere)
/// instead of persisting them in Firebase.
class RecentSearchCookie {
  static Future<List<String>> getAll(int userId) => impl.getRecentSearches(userId);
  static Future<void> save(int userId, String query) => impl.saveRecentSearch(userId, query);
  static Future<void> clear(int userId, {String? queryText}) =>
      impl.clearRecentSearches(userId, queryText: queryText);
}
