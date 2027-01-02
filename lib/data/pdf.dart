import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

/// Writes simple PDF files: A4 pages with a title and tables, nothing else.
///
/// Our own small writer because the PDF packages almost doubled the code the
/// browser loads in debug mode, and printing from a new browser tab is not
/// reliable in the app installed on a phone. It uses Helvetica, a font every
/// PDF reader has, so no font has to be put in the file.

/// One table, with an optional [heading] and [note] above it. Cells are text,
/// amounts (double, two decimals) or null (empty).
class PdfTable {
  final String? heading;
  final String? note;
  final List<String> header;
  final List<List<Object?>> rows;

  /// A last row in bold, for the totals.
  final List<Object?>? footer;

  /// From this column on, text is aligned right too (amounts always are).
  final int? rightFrom;

  /// The background of each row as 0xRRGGBB, null = white.
  final List<int?>? rowColors;

  /// Columns with a thick line on their left, between blocks of columns.
  final Set<int> blockStarts;

  const PdfTable({
    this.heading,
    this.note,
    required this.header,
    required this.rows,
    this.footer,
    this.rightFrom,
    this.rowColors,
    this.blockStarts = const {},
  });
}

Uint8List buildPdf({
  required String title,
  String subtitle = '',
  bool landscape = false,
  required List<PdfTable> tables,
}) {
  final w = _PdfWriter(landscape ? 842 : 595, landscape ? 595 : 842);
  w.paragraph(title, 13, bold: true);
  w.paragraph(subtitle, 8);
  for (final t in tables) {
    w.table(t);
  }
  return w.finish(title);
}

/// Places text on pages. Positions are in points (1/72 inch) from the top
/// left; PDF counts from the bottom, so they are turned around when written.
class _PdfWriter {
  static const _margin = 34.0; // 12 mm
  static const _pad = 3.0; // inside the cells

  final double width, height;
  final List<StringBuffer> _pages = [];
  double _y = 0;

  _PdfWriter(this.width, this.height) {
    _newPage();
  }

  double get _bottom => height - _margin;
  double get _room => width - 2 * _margin;

  void _newPage() {
    _pages.add(StringBuffer());
    _y = _margin;
  }

  void _text(String s, double x, double y, double size, {bool bold = false}) {
    final hex = _encode(s).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    _pages.last.writeln('BT /${bold ? 'F2' : 'F1'} ${_n(size)} Tf '
        '${_n(x)} ${_n(height - y)} Td <$hex> Tj ET');
  }

  /// Text over the whole width of the page.
  void paragraph(String text, double size, {bool bold = false}) {
    if (text.isEmpty) return;
    for (final line in _wrap(text, _room, size, bold)) {
      if (_y + size * 1.3 > _bottom) _newPage();
      _text(line, _margin, _y + size, size, bold: bold);
      _y += size * 1.3;
    }
  }

  void table(PdfTable t) {
    // Keep the heading together with the first rows.
    if (_y + 70 > _bottom) _newPage();
    _y += 8;
    if (t.heading != null) paragraph(t.heading!, 10, bold: true);
    if (t.note != null) paragraph(t.note!, 8);
    _y += 3;

    // The biggest text size at which no normal word has to be broken.
    var size = 8.0;
    var widths = _columnWidths(t, size);
    while (widths == null && size > 5) {
      size -= 0.5;
      widths = _columnWidths(t, size);
    }
    widths ??= List.filled(t.header.length, _room / t.header.length);

    void header() => _row(t, t.header, widths!, size, bold: true, fill: true);
    header();
    for (final (i, r) in t.rows.indexed) {
      _row(t, r, widths, size, color: t.rowColors?[i], onNewPage: header);
    }
    if (t.footer != null) _row(t, t.footer!, widths, size, bold: true, onNewPage: header);
  }

  /// Every column as wide as its longest text, if they all fit; otherwise the
  /// wide ones shrink, at most to their longest word. Null: still too wide.
  List<double>? _columnWidths(PdfTable t, double size) {
    final longest = List.filled(t.header.length, 0.0);
    final word = List.filled(t.header.length, 0.0);
    void measure(List<Object?> row, bool bold) {
      for (var i = 0; i < row.length; i++) {
        for (final line in _cellText(row[i]).split('\n')) {
          longest[i] = max(longest[i], _width(line, size, bold) + 2 * _pad + 0.1);
          for (final part in line.split(' ')) {
            // A very long word (a link in a note) is cut instead of making
            // the whole table smaller.
            word[i] = max(word[i],
                min(_width(part, size, bold) + 2 * _pad + 0.1, _room / 6));
          }
        }
      }
    }

    measure(t.header, true);
    for (final r in t.rows) {
      measure(r, false);
    }
    if (t.footer != null) measure(t.footer!, true);

    final all = longest.fold(0.0, (a, b) => a + b);
    if (all <= _room) return longest;
    final least = word.fold(0.0, (a, b) => a + b);
    if (least > _room) return null;
    final k = (_room - least) / (all - least);
    return [for (var i = 0; i < word.length; i++) word[i] + (longest[i] - word[i]) * k];
  }

  void _row(PdfTable t, List<Object?> cells, List<double> widths, double size,
      {bool bold = false, bool fill = false, int? color, void Function()? onNewPage}) {
    final lineHeight = size * 1.25;
    final lines = [
      for (var i = 0; i < cells.length; i++)
        _wrap(_cellText(cells[i]), widths[i] - 2 * _pad, size, bold),
    ];
    final count = lines.fold(1, (m, l) => max(m, l.length));
    // A row moves to the next page as a whole. Only one that is taller than
    // half a page is split.
    final perPart = max(1, ((height - 2 * _margin) / 2 / lineHeight).floor());
    for (var from = 0; from < count; from += perPart) {
      final n = min(perPart, count - from);
      final h = n * lineHeight + 2 * _pad;
      if (_y + h > _bottom) {
        _newPage();
        onNewPage?.call();
      }
      var x = _margin;
      for (var i = 0; i < cells.length; i++) {
        final box = '${_n(x)} ${_n(height - _y - h)} ${_n(widths[i])} ${_n(h)} re';
        if (color != null) {
          String part(int shift) => _n(((color >> shift) & 0xFF) / 255);
          _pages.last.writeln('${part(16)} ${part(8)} ${part(0)} rg $box f 0 g');
        }
        if (fill) _pages.last.writeln('0.87 g $box f 0 g');
        _pages.last.writeln('0.6 G 0.5 w $box S');
        if (t.blockStarts.contains(i)) {
          _pages.last.writeln('0.2 G 1.2 w ${_n(x)} ${_n(height - _y)} m '
              '${_n(x)} ${_n(height - _y - h)} l S');
        }
        final right = cells[i] is double || i >= (t.rightFrom ?? cells.length);
        for (var l = from; l < min(from + n, lines[i].length); l++) {
          final s = lines[i][l];
          _text(
              s,
              right ? x + widths[i] - _pad - _width(s, size, bold) : x + _pad,
              _y + _pad + (l - from) * lineHeight + size * 0.9,
              size,
              bold: bold);
        }
        x += widths[i];
      }
      _y += h;
    }
  }

  /// Puts the file together: the objects, then a table with the position of
  /// each one, as the PDF format wants.
  Uint8List finish(String title) {
    final out = BytesBuilder();
    final offsets = <int>[];
    void add(String s) => out.add(latin1.encode(s));
    void object(String body) {
      offsets.add(out.length);
      add('${offsets.length} 0 obj\n$body\nendobj\n');
    }

    String font(String name) => '<< /Type /Font /Subtype /Type1 /BaseFont /$name '
        '/Encoding /WinAnsiEncoding >>';
    // The title is written as UTF-16, which allows every letter.
    final titleHex =
        title.codeUnits.map((c) => c.toRadixString(16).padLeft(4, '0')).join();

    // Objects 1–5 are fixed; then two for each page: the page, its content.
    add('%PDF-1.4\n');
    object('<< /Type /Catalog /Pages 2 0 R >>');
    object('<< /Type /Pages /Count ${_pages.length} /Kids '
        '[${[for (var i = 0; i < _pages.length; i++) '${6 + 2 * i} 0 R'].join(' ')}] >>');
    object(font('Helvetica'));
    object(font('Helvetica-Bold'));
    object('<< /Title <feff$titleHex> >>');
    for (var i = 0; i < _pages.length; i++) {
      if (_pages.length > 1) {
        final number = '${i + 1} / ${_pages.length}';
        final hex = _encode(number).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
        _pages[i].writeln('BT /F1 7 Tf '
            '${_n(width - _margin - _width(number, 7, false))} 18 Td <$hex> Tj ET');
      }
      final content = _pages[i].toString();
      object('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${_n(width)} ${_n(height)}] '
          '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents ${7 + 2 * i} 0 R >>');
      object('<< /Length ${content.length} >>\nstream\n${content}endstream');
    }
    final start = out.length;
    add('xref\n0 ${offsets.length + 1}\n0000000000 65535 f \n');
    for (final o in offsets) {
      add('${o.toString().padLeft(10, '0')} 00000 n \n');
    }
    add('trailer\n<< /Size ${offsets.length + 1} /Root 1 0 R /Info 5 0 R >>\n'
        'startxref\n$start\n%%EOF\n');
    return out.toBytes();
  }
}

String _n(double v) => v.toStringAsFixed(2);

String _cellText(Object? v) => switch (v) {
      null => '',
      double d => d.toStringAsFixed(2),
      _ => v.toString().replaceAll('\r', ''),
    };

/// Splits [text] into lines of at most [room] points, between words when
/// possible.
List<String> _wrap(String text, double room, double size, bool bold) {
  final lines = <String>[];
  for (final paragraph in text.split('\n')) {
    var line = '';
    for (var word in paragraph.split(' ')) {
      final longer = line.isEmpty ? word : '$line $word';
      if (_width(longer, size, bold) <= room) {
        line = longer;
        continue;
      }
      if (line.isNotEmpty) lines.add(line);
      // A single word that is too long is cut.
      while (word.length > 1 && _width(word, size, bold) > room) {
        var n = word.length - 1;
        while (n > 1 && _width(word.substring(0, n), size, bold) > room) {
          n--;
        }
        lines.add(word.substring(0, n));
        word = word.substring(n);
      }
      line = word;
    }
    lines.add(line);
  }
  return lines;
}

/// Widths of the Helvetica characters 32–126, in thousandths of the size.
const _widths = [
  278, 278, 355, 556, 556, 889, 667, 191, 333, 333, 389, 584, 278, 333, 278, 278, // space–/
  556, 556, 556, 556, 556, 556, 556, 556, 556, 556, 278, 278, 584, 584, 584, 556, // 0–?
  1015, 667, 667, 722, 722, 667, 611, 778, 722, 278, 500, 667, 556, 833, 722, 778, // @–O
  667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 278, 278, 278, 469, 556, // P–_
  333, 556, 556, 500, 556, 556, 278, 556, 556, 222, 222, 500, 222, 833, 556, 556, // `–o
  556, 556, 333, 500, 278, 556, 500, 722, 500, 500, 500, 334, 260, 334, 584, // p–~
];

double _width(String s, double size, bool bold) {
  var sum = 0.0;
  for (final b in _encode(s)) {
    if (b >= 32 && b <= 126) {
      // Bold letters are a little wider; digits and signs are the same.
      sum += _widths[b - 32] * (bold && b >= 65 ? 1.1 : 1);
    } else {
      // Accented letters and symbols: the capitals are wider.
      sum += b == 0x85 || b == 0x97 || b == 0x99 ? 1000 : (b >= 0xC0 && b < 0xE0 ? 760 : 580);
    }
  }
  return sum * size / 1000;
}

/// Characters of the PDF's Windows-1252 text that have another code there.
const _special = {
  '€': 0x80, '…': 0x85, 'Š': 0x8A, 'Ž': 0x8E, '‘': 0x91, '’': 0x92, '“': 0x93,
  '”': 0x94, '•': 0x95, '–': 0x96, '—': 0x97, '™': 0x99, 'š': 0x9A, 'ž': 0x9E,
  '−': 0x2D, '✓': 0x58, // minus → -, tick → X
};

/// Letters the font doesn't have, written without their accent.
const _plain = {
  'č': 'c', 'ć': 'c', 'Č': 'C', 'Ć': 'C', 'đ': 'd', 'Đ': 'D', 'ě': 'e', 'ę': 'e',
  'ą': 'a', 'ă': 'a', 'ł': 'l', 'Ł': 'L', 'ń': 'n', 'ň': 'n', 'ő': 'o', 'ř': 'r',
  'Ř': 'R', 'ś': 's', 'Ś': 'S', 'ș': 's', 'ş': 's', 'Ș': 'S', 'Ş': 'S', 'ț': 't',
  'ţ': 't', 'Ț': 'T', 'ť': 't', 'ű': 'u', 'ů': 'u', 'ź': 'z', 'ż': 'z', 'Ż': 'Z',
};

/// Text as Windows-1252 bytes; what it can't write (e.g. emoji) becomes "?".
List<int> _encode(String s) => [
      for (final r in s.runes)
        if ((r >= 0x20 && r <= 0x7E) || (r >= 0xA0 && r <= 0xFF))
          r
        else
          _special[String.fromCharCode(r)] ??
              _plain[String.fromCharCode(r)]?.codeUnitAt(0) ??
              0x3F,
    ];
