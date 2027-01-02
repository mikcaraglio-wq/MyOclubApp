import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import '../data/reports.dart';
import '../l10n/l10n.dart';
import 'helpers.dart';

/// Downloads [report] as a CSV file that Excel opens directly.
void downloadCsv(Report report) {
  // The byte order mark tells Excel the file is UTF-8 (accents, €).
  _download('\uFEFF${report.toCsv()}'.toJS, 'text/csv;charset=utf-8',
      report.fileName('csv'));
}

/// Downloads [report] as a PDF file.
void downloadPdf(Report report) =>
    downloadPdfFile(reportPdf(report), report.fileName('pdf'));

void downloadPdfFile(Uint8List bytes, String fileName) =>
    _download(bytes.toJS, 'application/pdf', fileName);

/// Saves [content] (text or bytes) as a file on the computer or phone.
void _download(JSAny content, String type, String fileName) {
  final blob = web.Blob([content].toJS, web.BlobPropertyBag(type: type));
  final url = web.URL.createObjectURL(blob);
  (web.document.createElement('a') as web.HTMLAnchorElement)
    ..href = url
    ..download = fileName
    ..click();
  // Phones may start the download a little later: keep the file until then.
  Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
}

/// An app bar button offering "Download CSV" and, unless [csvOnly],
/// "Download PDF". [makeReport] makes the report when a choice is made, so the data
/// is loaded only then; errors are shown to the admin.
class ReportMenuButton extends StatelessWidget {
  final Future<Report> Function() makeReport;
  final bool csvOnly;

  /// Null = "Export".
  final String? tooltip;
  const ReportMenuButton(
      {super.key, required this.makeReport, this.csvOnly = false, this.tooltip});

  Future<void> _run(BuildContext context, String choice) async {
    try {
      final report = await makeReport();
      choice == 'pdf' ? downloadPdf(report) : downloadCsv(report);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: tooltip ?? tr('Export'),
        icon: const Icon(Icons.download),
        onSelected: (v) => _run(context, v),
        itemBuilder: (_) => [
          PopupMenuItem(
              value: 'csv',
              child: ListTile(
                  leading: const Icon(Icons.table_view), title: Text(tr('Download CSV (Excel)')))),
          if (!csvOnly)
            PopupMenuItem(
                value: 'pdf',
                child: ListTile(leading: const Icon(Icons.picture_as_pdf), title: Text(tr('Download PDF')))),
        ],
      );
}
