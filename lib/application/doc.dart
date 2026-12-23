/// A stored document. [pending] is true while a local change waits for the server.
final class Doc<T> {
  const Doc(this.id, this.value, {this.pending = false, this.createdAt});

  final String id;
  final T value;
  final bool pending;

  /// Null until the server confirms the creation.
  final DateTime? createdAt;
}

/// The documents of a query. Those that break their contract are counted in [invalid] instead of
/// hiding the rest.
final class DocList<T> {
  const DocList(this.docs, {this.invalid = 0});

  final List<Doc<T>> docs;
  final int invalid;

  Doc<T>? find(String? id) {
    for (final doc in docs) {
      if (doc.id == id) return doc;
    }
    return null;
  }
}
