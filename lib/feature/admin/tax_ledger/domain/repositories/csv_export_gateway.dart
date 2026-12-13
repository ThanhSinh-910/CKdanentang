import '../entities/csv_export_result.dart';

/// Cổng xuất báo cáo CSV đa nền tảng (thuần Domain, triển khai ở Data).
abstract interface class CsvExportGateway {
  Future<CsvExportResult> exportCsv({
    required String filename,
    required String csvContent,
  });
}
