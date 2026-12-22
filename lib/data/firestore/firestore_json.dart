import 'package:cloud_firestore/cloud_firestore.dart';

/// Fields every document has that are not part of the contracts.
const _repositoryFields = {'createdAt', 'updatedAt'};

/// Firestore data → contract JSON: timestamps become RFC 3339 text, repository fields are dropped.
Map<String, Object?> toContractJson(Map<String, Object?> data) => {
  for (final MapEntry(:key, :value) in data.entries)
    if (!_repositoryFields.contains(key)) key: _plain(value),
};

Object? _plain(Object? value) => switch (value) {
  final Timestamp t => t.toDate().toUtc().toIso8601String(),
  final Map<Object?, Object?> m => {for (final MapEntry(:key, :value) in m.entries) '$key': _plain(value)},
  final List<Object?> l => [for (final item in l) _plain(item)],
  _ => value,
};

Map<String, Object?> forCreate(Map<String, Object?> json) => {
  ...json,
  'createdAt': FieldValue.serverTimestamp(),
  'updatedAt': FieldValue.serverTimestamp(),
};

/// Only what changed between two versions of a document; a field that is gone is deleted.
Map<String, Object?> changes(Map<String, Object?> before, Map<String, Object?> after) => {
  for (final MapEntry(:key, :value) in after.entries)
    if (!_same(before[key], value)) key: value,
  for (final key in before.keys)
    if (!after.containsKey(key)) key: FieldValue.delete(),
};

bool _same(Object? a, Object? b) {
  if (a is Map && b is Map) {
    return a.length == b.length && a.keys.every((k) => b.containsKey(k) && _same(a[k], b[k]));
  }
  if (a is List && b is List) {
    return a.length == b.length && [for (var i = 0; i < a.length; i++) _same(a[i], b[i])].every((same) => same);
  }
  return a == b;
}
