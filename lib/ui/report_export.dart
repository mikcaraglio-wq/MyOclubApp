import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import '../data/reports.dart';
import 'helpers.dart';

/// Downloads [report] as a CSV file that Excel opens directly.
void downloadCsv(Report report) {
  // The byte order mark tells Excel the file is UTF-8 (accents, €).
  _download('\uFEFF${report.toCsv()}', 'text/csv;charset=utf-8',
      report.fileName('csv'));
}

/// The address of [report] as a printable page that starts the browser's
/// print dialog ("Save as PDF" makes the PDF), like the budget.
String _printUrl(Report report) => web.URL.createObjectURL(web.Blob(
    [reportHtml(report).toJS].toJS, web.BlobPropertyBag(type: 'text/html')));

void _download(String content, String type, String fileName) {
  final blob = web.Blob([content.toJS].toJS, web.BlobPropertyBag(type: type));
  final url = web.URL.createObjectURL(blob);
  (web.document.createElement('a') as web.HTMLAnchorElement)
    ..href = url
    ..download = fileName
    ..click();
  web.URL.revokeObjectURL(url);
}

/// The printable page: one plain HTML table.
String reportHtml(Report r) {
  String esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
  String cell(Object? v) => switch (v) {
        null => '<td></td>',
        double d => '<td class="n">${d < 0 ? '−' : ''}${d.abs().toStringAsFixed(2)}</td>',
        _ => '<td>${esc(v.toString())}</td>',
      };
  final head = r.header.map((h) => '<th>${esc(h)}</th>').join();
  final body = r.rows.map((row) => '<tr>${row.map(cell).join()}</tr>').join('\n');
  return '''<!DOCTYPE html>
<html><head><meta charset="utf-8">
<title>${esc(r.title)}</title>
<style>
  @page { size: A4 ${r.landscape ? 'landscape' : 'portrait'}; margin: 12mm; }
  body { font-family: sans-serif; font-size: 10px; }
  h1 { font-size: 15px; margin: 0 0 2px; }
  table { border-collapse: collapse; margin-top: 8px; }
  th, td { border: 1px solid #999; padding: 3px 5px; vertical-align: top; }
  th { background: #ddd; text-align: left; }
  .n { text-align: right; white-space: nowrap; }
  tr { break-inside: avoid; }
  thead { display: table-header-group; }
</style></head>
<body onload="window.print()">
<h1>${esc(r.title)}</h1>
<div>${esc(r.subtitle)}</div>
<table><thead><tr>$head</tr></thead>
<tbody>
$body
</tbody></table>
</body></html>''';
}

/// An app bar button offering "Download CSV" and, unless [csvOnly],
/// "Print / PDF". [makeReport] makes the report when a choice is made, so the data
/// is loaded only then; errors are shown to the admin.
class ReportMenuButton extends StatelessWidget {
  final Future<Report> Function() makeReport;
  final bool csvOnly;
  final String tooltip;
  const ReportMenuButton(
      {super.key, required this.makeReport, this.csvOnly = false, this.tooltip = 'Export'});

  Future<void> _run(BuildContext context, String choice) async {
    // The print tab is opened right away, while the tap still counts: browsers
    // (Safari above all) block tabs opened after waiting for the data.
    final tab = choice == 'print' ? web.window.open('', '_blank') : null;
    if (choice == 'print' && tab == null) {
      showInfo(context, 'The browser blocked the new tab: allow pop-ups for this site.');
      return;
    }
    try {
      final report = await makeReport();
      if (tab != null) {
        tab.location.href = _printUrl(report);
      } else {
        downloadCsv(report);
      }
    } catch (e) {
      tab?.close();
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: tooltip,
        icon: const Icon(Icons.download),
        onSelected: (v) => _run(context, v),
        itemBuilder: (_) => [
          const PopupMenuItem(
              value: 'csv',
              child: ListTile(
                  leading: Icon(Icons.table_view), title: Text('Download CSV (Excel)'))),
          if (!csvOnly)
            const PopupMenuItem(
                value: 'print',
                child: ListTile(leading: Icon(Icons.print), title: Text('Print / PDF'))),
        ],
      );
}
