import '../../domain/repositories/csv_export_gateway.dart';
import 'csv_exporter.dart';

/// Triển khai CsvExportGateway theo nền tảng (Web / IO / Stub).
class PlatformCsvExportGateway implements CsvExportGateway {
  const PlatformCsvExportGateway();

  @override
  Future<CsvExportResult> exportCsv({
    required String filename,
    required String csvContent,
  }) {
    return exportCsvReport(
      filename: filename,
      csvContent: csvContent,
    );
  }
}
