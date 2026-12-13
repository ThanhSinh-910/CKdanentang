/// Kết quả xuất báo cáo CSV thu thuế (thuần Domain, không phụ thuộc I/O hoặc Web).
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
