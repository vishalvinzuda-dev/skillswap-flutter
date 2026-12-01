import 'dart:convert';
import 'dart:js_interop';

@JS('document.cookie')
external String get _documentCookie;

@JS('document.cookie')
external set _documentCookie(String value);

String _cookieName(int userId) => 'skillswap_recent_searches_$userId';

List<String> _readCookieList(int userId) {
  final name = '${_cookieName(userId)}=';
  final cookies = _documentCookie.split(';');
  for (final raw in cookies) {
    final trimmed = raw.trim();
    if (trimmed.startsWith(name)) {
      final encoded = trimmed.substring(name.length);
      if (encoded.isEmpty) return [];
      try {
        final decoded = jsonDecode(Uri.decodeComponent(encoded));
        if (decoded is List) {
          return decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {}
    }
  }
  return [];
}

void _writeCookieList(int userId, List<String> items) {
  final name = _cookieName(userId);
  if (items.isEmpty) {
    _documentCookie = '$name=; path=/; max-age=0; SameSite=Lax';
    return;
  }
  final payload = Uri.encodeComponent(jsonEncode(items));
  // 30-day persistent cookie
  _documentCookie = '$name=$payload; path=/; max-age=2592000; SameSite=Lax';
}

Future<List<String>> getRecentSearches(int userId) async {
  return _readCookieList(userId);
}

Future<void> saveRecentSearch(int userId, String query) async {
  final q = query.trim();
  if (q.isEmpty) return;
  final current = _readCookieList(userId);
  current.remove(q);
  current.insert(0, q);
  if (current.length > 10) current.removeRange(10, current.length);
  _writeCookieList(userId, current);
}

Future<void> clearRecentSearches(int userId, {String? queryText}) async {
  if (queryText == null) {
    _writeCookieList(userId, []);
    return;
  }
  final current = _readCookieList(userId);
  current.remove(queryText);
  _writeCookieList(userId, current);
}
