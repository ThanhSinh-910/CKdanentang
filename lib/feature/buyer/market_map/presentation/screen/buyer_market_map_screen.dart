import 'package:flutter/material.dart';
import 'package:dngo/core/config/route_name.dart';
import 'package:dngo/core/dependency/injection.dart';
import 'package:dngo/core/models/market_map_model.dart';
import 'package:dngo/core/services/market_manager_service.dart';
import 'package:dngo/core/theme/app_colors.dart';

/// Sơ đồ chợ tương tác dành cho Người mua: chọn khu chợ, tìm sạp, chạm vào kiot
/// để xem vị trí/trạng thái mở cửa và đi thẳng vào gian hàng.
class BuyerMarketMapScreen extends StatefulWidget {
  final MarketManagerService? marketManagerService;

  const BuyerMarketMapScreen({super.key, this.marketManagerService});

  @override
  State<BuyerMarketMapScreen> createState() => _BuyerMarketMapScreenState();
}

class _BuyerMarketMapScreenState extends State<BuyerMarketMapScreen> {
  static const List<({String id, String label})> _markets = [
    (id: 'C01', label: 'Chợ Bến Thành'),
    (id: 'DN01', label: 'Chợ Hàn'),
    (id: 'DN02', label: 'Chợ Bắc Mỹ An'),
  ];

  late final MarketManagerService _service;
  String _selectedMarketId = 'C01';
  String _searchQuery = '';
  bool _isLoading = true;
  String? _errorMessage;
  MarketMapResponse? _mapData;
  MapStoreInfo? _selectedStore;

  @override
  void initState() {
    super.initState();
    _service = widget.marketManagerService ??
        (isDependencyRegistered<MarketManagerService>()
            ? getIt<MarketManagerService>()
            : MarketManagerService());
    _loadMap();
  }

  Future<void> _loadMap() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _selectedStore = null;
    });
    try {
      final data = await _service.getMapData(marketId: _selectedMarketId);
      if (!mounted) return;
      setState(() {
        _mapData = data;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Không thể tải sơ đồ chợ: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final allStores = _mapData?.stores ?? const <MapStoreInfo>[];
    final filteredStores = _searchQuery.trim().isEmpty
        ? allStores
        : allStores
            .where((s) => s.tenGianHang
                .toLowerCase()
                .contains(_searchQuery.trim().toLowerCase()))
            .toList();

    final rows = _mapData?.grid?.rows ?? _mapData?.market?.gridRows ?? 6;
    final cols =
        _mapData?.grid?.columns ?? _mapData?.market?.gridColumns ?? 6;

    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? cs.surface : AppColors.mintSurface,
      appBar: AppBar(
        backgroundColor: cs.surfaceContainerLowest,
        foregroundColor: cs.onSurface,
        elevation: 0,
        title: const Text(
          'Sơ đồ chợ trực quan',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            onPressed: _loadMap,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _markets.map((m) {
                      final selected = _selectedMarketId == m.id;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(m.label),
                          selected: selected,
                          selectedColor: AppColors.primaryLight,
                          backgroundColor: AppColors.mintSurface,
                          labelStyle: TextStyle(
                            color: selected ? Colors.white : AppColors.forestInk,
                            fontWeight: FontWeight.w700,
                          ),
                          onSelected: (_) {
                            setState(() => _selectedMarketId = m.id);
                            _loadMap();
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'Tìm nhanh tên sạp (vd: Cô Ba, Hải sản, Rau...)',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    filled: true,
                    fillColor: AppColors.mintSurface,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Row(
                  children: [
                    _LegendDot(color: AppColors.primaryLight, label: 'Đang mở'),
                    SizedBox(width: 14),
                    _LegendDot(color: Colors.grey, label: 'Tạm nghỉ'),
                    SizedBox(width: 14),
                    _LegendDot(color: AppColors.accentOrange, label: 'Đang chọn'),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_errorMessage!, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: _loadMap,
                              child: const Text('Thử lại'),
                            ),
                          ],
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final safeCols = cols < 2 ? 4 : cols;
                          final safeRows = rows < 2 ? 4 : rows;
                          final cellSize = ((constraints.maxWidth - 36) /
                                  safeCols)
                              .clamp(56.0, 96.0);
                          final gridW = cellSize * safeCols;
                          final gridH = cellSize * safeRows;

                          return InteractiveViewer(
                            boundaryMargin: const EdgeInsets.all(60),
                            minScale: 0.7,
                            maxScale: 2.5,
                            child: Center(
                              child: Container(
                                margin: const EdgeInsets.all(16),
                                width: gridW,
                                height: gridH,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: AppColors.mintBorder,
                                    width: 1.5,
                                  ),
                                ),
                                child: Stack(
                                  children: [
                                    for (int r = 0; r < safeRows; r++)
                                      for (int c = 0; c < safeCols; c++)
                                        Positioned(
                                          left: c * cellSize,
                                          top: r * cellSize,
                                          width: cellSize,
                                          height: cellSize,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              border: Border.all(
                                                color: const Color(0xFFF1F5F9),
                                              ),
                                            ),
                                            alignment: Alignment.topLeft,
                                            padding: const EdgeInsets.all(4),
                                            child: Text(
                                              '${r + 1}-${c + 1}',
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                color: Colors.grey.shade400,
                                              ),
                                            ),
                                          ),
                                        ),
                                    for (final store in filteredStores)
                                      if (store.hasPosition)
                                        Positioned(
                                          left: ((store.gridCol! - 1)
                                                  .clamp(0, safeCols - 1)) *
                                              cellSize,
                                          top: ((store.gridRow! - 1)
                                                  .clamp(0, safeRows - 1)) *
                                              cellSize,
                                          width: cellSize,
                                          height: cellSize,
                                          child: Padding(
                                            padding: const EdgeInsets.all(4),
                                            child: InkWell(
                                              onTap: () => setState(
                                                  () => _selectedStore = store),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              child: AnimatedContainer(
                                                duration: const Duration(
                                                    milliseconds: 180),
                                                decoration: BoxDecoration(
                                                  color: _selectedStore
                                                              ?.maGianHang ==
                                                          store.maGianHang
                                                      ? AppColors.accentOrange
                                                      : (store.isOpen
                                                          ? AppColors.primaryLight
                                                          : Colors.grey.shade500),
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: Colors.black
                                                          .withValues(alpha: 0.1),
                                                      blurRadius: 4,
                                                    ),
                                                  ],
                                                ),
                                                padding: const EdgeInsets.all(4),
                                                child: Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    const Icon(
                                                      Icons.storefront,
                                                      color: Colors.white,
                                                      size: 16,
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      store.tenGianHang,
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      textAlign:
                                                          TextAlign.center,
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 9.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
          if (_selectedStore != null) _buildSelectedBanner(_selectedStore!),
        ],
      ),
    );
  }

  Widget _buildSelectedBanner(MapStoreInfo store) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        boxShadow: [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.mintSurface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.storefront_rounded,
              color: AppColors.primaryLight,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  store.tenGianHang,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: AppColors.forestInk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${store.viTri ?? 'Kiot chợ'} • ${store.isOpen ? 'Đang mở cửa' : 'Tạm nghỉ'}',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: store.isOpen
                        ? AppColors.primaryLight
                        : Colors.redAccent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pushNamed(
              context,
              RouteName.shop,
              arguments: store.maGianHang,
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryLight,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Vào sạp'),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
      ],
    );
  }
}
