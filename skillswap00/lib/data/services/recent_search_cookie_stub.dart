import 'dart:convert';

final Map<int, List<String>> _memoryStore = {};

Future<List<String>> getRecentSearches(int userId) async {
  return List<String>.from(_memoryStore[userId] ?? const []);
}

Future<void> saveRecentSearch(int userId, String query) async {
  final q = query.trim();
  if (q.isEmpty) return;
  final current = List<String>.from(_memoryStore[userId] ?? const []);
  current.remove(q);
  current.insert(0, q);
  if (current.length > 10) current.removeRange(10, current.length);
  _memoryStore[userId] = current;
  jsonEncode(current);
}

Future<void> clearRecentSearches(int userId, {String? queryText}) async {
  if (queryText == null) {
    _memoryStore.remove(userId);
    return;
  }
  final current = List<String>.from(_memoryStore[userId] ?? const []);
  current.remove(queryText);
  _memoryStore[userId] = current;
}
