import '../../../../../core/usecase/usecase.dart';
import '../entities/csv_export_result.dart';
import '../entities/market_finance_entities.dart';
import '../repositories/csv_export_gateway.dart';
import '../repositories/market_finance_repository.dart';

class GetTaxOverviewUseCase
    implements UseCase<TaxOverviewSummaryEntity, String> {
  final MarketFinanceRepository _repository;

  const GetTaxOverviewUseCase(this._repository);

  @override
  Future<TaxOverviewSummaryEntity> call(String month) {
    return _repository.getTaxOverview(month);
  }
}

class CollectStallTaxParams {
  final StallTaxStatusEntity stall;
  final String paymentMethod;
  final String note;

  const CollectStallTaxParams({
    required this.stall,
    required this.paymentMethod,
    this.note = '',
  });
}

class CollectStallTaxUseCase
    implements UseCase<TaxReceiptEntity, CollectStallTaxParams> {
  final MarketFinanceRepository _repository;

  const CollectStallTaxUseCase(this._repository);

  @override
  Future<TaxReceiptEntity> call(CollectStallTaxParams params) {
    return _repository.collectTax(
      stall: params.stall,
      paymentMethod: params.paymentMethod,
      note: params.note,
    );
  }
}

class GetMarketLedgerUseCase
    implements UseCase<List<MarketLedgerEntryEntity>, NoParams> {
  final MarketFinanceRepository _repository;

  const GetMarketLedgerUseCase(this._repository);

  @override
  Future<List<MarketLedgerEntryEntity>> call(NoParams params) {
    return _repository.getLedgerEntries();
  }
}

class AddMarketLedgerParams {
  final String title;
  final String category;
  final double amount;
  final bool isIncome;
  final String note;

  const AddMarketLedgerParams({
    required this.title,
    required this.category,
    required this.amount,
    required this.isIncome,
    this.note = '',
  });
}

class AddMarketLedgerEntryUseCase
    implements UseCase<MarketLedgerEntryEntity, AddMarketLedgerParams> {
  final MarketFinanceRepository _repository;

  const AddMarketLedgerEntryUseCase(this._repository);

  @override
  Future<MarketLedgerEntryEntity> call(AddMarketLedgerParams params) {
    return _repository.addLedgerEntry(
      title: params.title,
      category: params.category,
      amount: params.amount,
      isIncome: params.isIncome,
      note: params.note,
    );
  }
}

/// Tạo chuỗi CSV chuẩn RFC-4180 kèm UTF-8 BOM (\uFEFF) để mở tiếng Việt trên Excel.
class GenerateTaxCsvUseCase
    implements UseCase<String, TaxOverviewSummaryEntity> {
  const GenerateTaxCsvUseCase();

  @override
  Future<String> call(TaxOverviewSummaryEntity summary) async {
    return generateSync(summary);
  }

  String generateSync(TaxOverviewSummaryEntity summary) {
    final buffer = StringBuffer('\uFEFF');
    buffer.writeln(
      'Mã hóa đơn,Mã sạp,Tên gian hàng,Tiểu thương,Tháng,Số tiền (VND),Phương thức,Người thu,Thời gian,Ghi chú',
    );
    for (final r in summary.receipts) {
      final row = [
        r.receiptId,
        r.stallCode,
        r.stallName,
        r.ownerName,
        r.month,
        r.amount.toStringAsFixed(0),
        r.paymentMethod,
        r.collectorName,
        r.createdAt.toIso8601String(),
        r.note,
      ].map(_escapeCsv).join(',');
      buffer.writeln(row);
    }
    return buffer.toString();
  }

  static String _escapeCsv(String value) {
    final needsQuotes = value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuotes) return value;
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }
}

class ExportTaxCsvParams {
  final String filename;
  final String csvContent;

  const ExportTaxCsvParams({
    required this.filename,
    required this.csvContent,
  });
}

class ExportTaxCsvUseCase
    implements UseCase<CsvExportResult, ExportTaxCsvParams> {
  final CsvExportGateway _gateway;

  const ExportTaxCsvUseCase(this._gateway);

  @override
  Future<CsvExportResult> call(ExportTaxCsvParams params) {
    return _gateway.exportCsv(
      filename: params.filename,
      csvContent: params.csvContent,
    );
  }
}
