import 'dart:convert';
import 'dart:js_interop';
import 'package:flutter/services.dart';
import 'package:web/web.dart' as web;
import 'csv_exporter.dart';

Future<CsvExportResult> exportCsvReport({
  required String filename,
  required String csvContent,
}) async {
  String? downloadedName;
  try {
    final bytes = utf8.encode(csvContent);
    final jsBytes = bytes.toJS;
    final blob = web.Blob(
      [jsBytes].toJS,
      web.BlobPropertyBag(type: 'text/csv;charset=utf-8;'),
    );
    final url = web.URL.createObjectURL(blob);
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = url
      ..download = filename
      ..style.display = 'none';
    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    web.URL.revokeObjectURL(url);
    downloadedName = filename;
  } catch (_) {}

  bool copied = false;
  try {
    await Clipboard.setData(ClipboardData(text: csvContent));
    copied = true;
  } catch (_) {}

  return CsvExportResult(
    savedFilePath: downloadedName,
    copiedToClipboard: copied,
    csvContent: csvContent,
  );
}
