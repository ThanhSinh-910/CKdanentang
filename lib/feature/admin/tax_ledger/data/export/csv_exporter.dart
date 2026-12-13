export 'csv_exporter_stub.dart'
    if (dart.library.js_interop) 'csv_exporter_web.dart'
    if (dart.library.io) 'csv_exporter_io.dart';

class CsvExportResult {
  final String? savedFilePath;
  final bool copiedToClipboard;
  final String csvContent;

  const CsvExportResult({
    this.savedFilePath,
    required this.copiedToClipboard,
    required this.csvContent,
  });
}
