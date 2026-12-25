import 'dart:convert';
import 'dart:typed_data';

typedef ReceiptImage = ({Uint8List jpeg, int width, int height});

/// The pages of a receipt in one PDF (RF-FIN-82). The images go in as they are. The same images
/// always give the same file, so Google Drive does not keep it twice (RF-HUB-14).
Uint8List receiptPdf(List<ReceiptImage> pages) {
  final out = BytesBuilder();
  final offsets = <int>[];
  void text(String value) => out.add(latin1.encode(value));
  void object(void Function() body) {
    offsets.add(out.length);
    text('${offsets.length} 0 obj\n');
    body();
    text('\nendobj\n');
  }

  void stream(String entries, List<int> bytes) {
    text('<<$entries /Length ${bytes.length}>>\nstream\n');
    out.add(bytes);
    text('\nendstream');
  }

  text('%PDF-1.4\n');
  // Object 1 is the catalogue and 2 the list; each page then has 3: itself, its drawing and its image.
  object(() => text('<</Type /Catalog /Pages 2 0 R>>'));
  object(() {
    final kids = [for (var i = 0; i < pages.length; i++) '${3 + i * 3} 0 R'].join(' ');
    text('<</Type /Pages /Kids [$kids] /Count ${pages.length}>>');
  });
  for (final (index, page) in pages.indexed) {
    final first = 3 + index * 3;
    // As wide as an A4 page.
    const width = 595;
    final height = (width * page.height / page.width).round();
    object(
      () => text(
        '<</Type /Page /Parent 2 0 R /MediaBox [0 0 $width $height] '
        '/Resources <</XObject <</I ${first + 2} 0 R>>>> /Contents ${first + 1} 0 R>>',
      ),
    );
    object(() => stream('', latin1.encode('q $width 0 0 $height 0 0 cm /I Do Q')));
    object(
      () => stream(
        '/Type /XObject /Subtype /Image /Width ${page.width} /Height ${page.height} '
        '/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode',
        page.jpeg,
      ),
    );
  }
  final table = out.length;
  text('xref\n0 ${offsets.length + 1}\n0000000000 65535 f \n');
  for (final offset in offsets) {
    text('${'$offset'.padLeft(10, '0')} 00000 n \n');
  }
  text('trailer\n<</Size ${offsets.length + 1} /Root 1 0 R>>\nstartxref\n$table\n%%EOF\n');
  return out.takeBytes();
}
