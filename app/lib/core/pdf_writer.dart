import 'dart:convert';
import 'dart:typed_data';

/// 아주 작은 PDF 작성기. 페이지마다 JPEG(DCTDecode) 한 장만 넣는다.
///
/// `docs/design.js` 의 PDF 작성기와 같은 구조다. 외부 라이브러리를 쓰지 않는다.
/// 페이지 크기는 mm 로 받아 포인트(pt)로 바꾼다(1pt = 25.4/72mm).
class PdfPageImage {
  const PdfPageImage({
    required this.jpeg,
    required this.pixelWidth,
    required this.pixelHeight,
    required this.widthMm,
    required this.heightMm,
  });

  final Uint8List jpeg;
  final int pixelWidth;
  final int pixelHeight;
  final double widthMm;
  final double heightMm;
}

/// 페이지 목록 → PDF 바이트.
Uint8List buildCardPdf(List<PdfPageImage> pages) {
  if (pages.isEmpty) {
    throw ArgumentError('PDF 페이지가 없습니다.');
  }
  const double ptPerMm = 72 / 25.4;
  final List<Map<String, Object>> objects = <Map<String, Object>>[];
  final List<String> kids = <String>[];

  for (var i = 0; i < pages.length; i++) {
    final PdfPageImage page = pages[i];
    final int pageNum = 3 + i * 3;
    final String pw = (page.widthMm * ptPerMm).toStringAsFixed(2);
    final String ph = (page.heightMm * ptPerMm).toStringAsFixed(2);
    final String content = 'q $pw 0 0 $ph 0 0 cm /Im0 Do Q';
    objects.add(<String, Object>{
      'num': pageNum,
      'text':
          '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $pw $ph] '
              '/Resources << /XObject << /Im0 ${pageNum + 2} 0 R >> >> '
              '/Contents ${pageNum + 1} 0 R >>',
    });
    objects.add(<String, Object>{
      'num': pageNum + 1,
      'text': '<< /Length ${content.length} >>\nstream\n$content\nendstream',
    });
    objects.add(<String, Object>{
      'num': pageNum + 2,
      'jpeg': page.jpeg,
      'w': page.pixelWidth,
      'h': page.pixelHeight,
    });
    kids.add('$pageNum 0 R');
  }
  objects.add(<String, Object>{'num': 1, 'text': '<< /Type /Catalog /Pages 2 0 R >>'});
  objects.add(<String, Object>{
    'num': 2,
    'text': '<< /Type /Pages /Count ${pages.length} /Kids [${kids.join(' ')}] >>',
  });
  objects.sort(
    (Map<String, Object> a, Map<String, Object> b) =>
        (a['num']! as int).compareTo(b['num']! as int),
  );

  final BytesBuilder out = BytesBuilder(copy: false);
  final Map<int, int> offsets = <int, int>{};
  int pos = 0;
  void push(Uint8List bytes) {
    out.add(bytes);
    pos += bytes.length;
  }

  void pushString(String value) {
    final Uint8List bytes = Uint8List(value.length);
    for (var i = 0; i < value.length; i++) {
      bytes[i] = value.codeUnitAt(i) & 0xff;
    }
    push(bytes);
  }

  pushString('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n');
  for (final Map<String, Object> object in objects) {
    final int num = object['num']! as int;
    offsets[num] = pos;
    pushString('$num 0 obj\n');
    final Object? jpeg = object['jpeg'];
    if (jpeg is Uint8List) {
      pushString(
        '<< /Type /XObject /Subtype /Image /Width ${object['w']} '
        '/Height ${object['h']} /ColorSpace /DeviceRGB '
        '/BitsPerComponent 8 /Filter /DCTDecode /Length ${jpeg.length} >>\nstream\n',
      );
      push(jpeg);
      pushString('\nendstream\nendobj\n');
    } else {
      pushString('${object['text']}\nendobj\n');
    }
  }

  final int size = objects.length + 1;
  final int startxref = pos;
  final StringBuffer xref = StringBuffer('xref\n0 $size\n0000000000 65535 f \n');
  for (var n = 1; n < size; n++) {
    xref.write('${offsets[n].toString().padLeft(10, '0')} 00000 n \n');
  }
  xref.write('trailer\n<< /Size $size /Root 1 0 R >>\nstartxref\n$startxref\n%%EOF\n');
  pushString(xref.toString());

  return out.takeBytes();
}

/// PDF 안의 페이지 수. 테스트와 확인용이다.
int pdfPageCount(Uint8List bytes) {
  return '/Type /Page '.allMatches(latin1.decode(bytes, allowInvalid: true)).length;
}
