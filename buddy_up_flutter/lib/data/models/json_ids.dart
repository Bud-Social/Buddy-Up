/// Primary/foreign-key coercion for API payloads.
///
/// The backend serializes several ids as JSON ints (auto-increment comment
/// ids, self-FK `parent_id`, community comment ids) while the freezed models
/// type them as `String`. The generated parser does a hard `as String`, so a
/// single int id throws a `TypeError` and takes the whole list down with it —
/// this is what broke loading feed comments ("Could not load comments.") even
/// though the create call itself succeeded.
///
/// Call this from a model's `fromJson` factory *before* the generated parser
/// runs; it copies the map and stringifies only the listed keys.
Map<String, dynamic> coerceIdFields(
  Map<String, dynamic> json,
  Iterable<String> fields,
) {
  final out = Map<String, dynamic>.from(json);
  for (final field in fields) {
    final value = out[field];
    if (value is num) {
      out[field] = value.toInt().toString();
    }
  }
  return out;
}
