import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/usecase/usecase.dart';
import '../../domain/entities/csv_export_result.dart';
import '../../domain/entities/market_finance_entities.dart';
import '../../domain/usecases/market_finance_usecases.dart';
import 'admin_finance_state.dart';

class AdminFinanceCubit extends Cubit<AdminFinanceState> {
  final GetTaxOverviewUseCase _getTaxOverview;
  final CollectStallTaxUseCase _collectTax;
  final GetMarketLedgerUseCase _getLedger;
  final AddMarketLedgerEntryUseCase _addLedgerEntry;
  final GenerateTaxCsvUseCase _generateTaxCsv;
  final ExportTaxCsvUseCase? _exportTaxCsv;

  AdminFinanceCubit({
    GetTaxOverviewUseCase? getTaxOverview,
    CollectStallTaxUseCase? collectTax,
    GetMarketLedgerUseCase? getLedger,
    AddMarketLedgerEntryUseCase? addLedgerEntry,
    GenerateTaxCsvUseCase? generateTaxCsv,
    ExportTaxCsvUseCase? exportTaxCsv,
  })  : _getTaxOverview = getTaxOverview ?? getIt<GetTaxOverviewUseCase>(),
        _collectTax = collectTax ?? getIt<CollectStallTaxUseCase>(),
        _getLedger = getLedger ?? getIt<GetMarketLedgerUseCase>(),
        _addLedgerEntry =
            addLedgerEntry ?? getIt<AddMarketLedgerEntryUseCase>(),
        _generateTaxCsv = generateTaxCsv ?? const GenerateTaxCsvUseCase(),
        _exportTaxCsv = exportTaxCsv ??
            (isDependencyRegistered<ExportTaxCsvUseCase>()
                ? getIt<ExportTaxCsvUseCase>()
                : null),
        super(AdminFinanceState.initial());

  Future<void> loadTaxOverview({String? month}) async {
    final targetMonth = month ?? state.selectedMonth;
    emit(state.copyWith(
      isLoading: true,
      selectedMonth: targetMonth,
      clearError: true,
      clearSuccess: true,
    ));
    try {
      final overview = await _getTaxOverview(targetMonth);
      if (isClosed) return;
      emit(state.copyWith(isLoading: false, taxOverview: overview));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(
        isLoading: false,
        errorMessage: 'Không thể tải dữ liệu thuế: $e',
      ));
    }
  }

  Future<void> collectTax({
    required StallTaxStatusEntity stall,
    required String paymentMethod,
    String note = '',
  }) async {
    emit(state.copyWith(isSubmitting: true, clearError: true, clearSuccess: true));
    try {
      final receipt = await _collectTax(
        CollectStallTaxParams(
          stall: stall,
          paymentMethod: paymentMethod,
          note: note,
        ),
      );
      final overview = await _getTaxOverview(state.selectedMonth);
      final ledger = await _getLedger(const NoParams());
      if (isClosed) return;
      emit(state.copyWith(
        isSubmitting: false,
        taxOverview: overview,
        ledgerEntries: ledger,
        successMessage: 'Đã lập hóa đơn ${receipt.receiptId}',
      ));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(
        isSubmitting: false,
        errorMessage: 'Lỗi thu thuế: $e',
      ));
    }
  }

  Future<CsvExportResult?> exportTaxCsv() async {
    final overview = state.taxOverview;
    if (overview == null) return null;
    final csv = await _generateTaxCsv(overview);
    final result = _exportTaxCsv != null
        ? await _exportTaxCsv(
            ExportTaxCsvParams(
              filename: 'bao-cao-thu-thue-${overview.month}.csv',
              csvContent: csv,
            ),
          )
        : CsvExportResult(
            copiedToClipboard: false,
            csvContent: csv,
          );
    if (!isClosed) {
      emit(state.copyWith(
        successMessage: result.savedFilePath != null
            ? 'Đã xuất CSV: ${result.savedFilePath}'
            : 'Đã chuẩn bị báo cáo CSV thu thuế',
      ));
    }
    return result;
  }

  Future<void> loadLedger() async {
    emit(state.copyWith(isLoading: true, clearError: true, clearSuccess: true));
    try {
      final entries = await _getLedger(const NoParams());
      if (isClosed) return;
      emit(state.copyWith(isLoading: false, ledgerEntries: entries));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(
        isLoading: false,
        errorMessage: 'Không thể tải sổ chợ: $e',
      ));
    }
  }

  void setLedgerFilter(String filter) {
    emit(state.copyWith(ledgerFilter: filter));
  }

  Future<void> addLedgerEntry({
    required String title,
    required String category,
    required double amount,
    required bool isIncome,
    String note = '',
  }) async {
    emit(state.copyWith(isSubmitting: true, clearError: true, clearSuccess: true));
    try {
      await _addLedgerEntry(
        AddMarketLedgerParams(
          title: title,
          category: category,
          amount: amount,
          isIncome: isIncome,
          note: note,
        ),
      );
      final entries = await _getLedger(const NoParams());
      if (isClosed) return;
      emit(state.copyWith(
        isSubmitting: false,
        ledgerEntries: entries,
        successMessage: 'Đã ghi bút toán vào sổ chợ',
      ));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(
        isSubmitting: false,
        errorMessage: 'Không thể thêm bút toán: $e',
      ));
    }
  }
}
