/// A piece of text and where it is on the page.
typedef PlacedText = ({String text, double left, double top, double bottom});

/// Text recognition returns columns apart, "TOTAL" in one place and "12,40" in another. This puts
/// back together what is side by side on the paper, from top to bottom.
List<String> receiptRows(Iterable<PlacedText> pieces) {
  double middle(PlacedText piece) => (piece.top + piece.bottom) / 2;
  final sorted = [...pieces]..sort((a, b) => middle(a).compareTo(middle(b)));
  final rows = <List<PlacedText>>[];
  for (final piece in sorted) {
    final row = rows.lastOrNull;
    // Half of the smaller height: lines close to each other stay apart.
    final isSameRow =
        row != null &&
        (middle(piece) - middle(row.last)).abs() <
            [piece, row.last].map((p) => p.bottom - p.top).reduce((a, b) => a < b ? a : b) / 2;
    isSameRow ? row.add(piece) : rows.add([piece]);
  }
  return [for (final row in rows) (row..sort((a, b) => a.left.compareTo(b.left))).map((piece) => piece.text).join(' ')];
}
