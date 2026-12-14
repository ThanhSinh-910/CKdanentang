import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/services/address_book_service.dart';
import '../../../../../core/services/geocoding_service.dart';
import '../../../../../core/services/location_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/price_formatter.dart';

class PickedMapLocation {
  final String address;
  final double lat;
  final double lng;
  final double distanceKm;
  final double shippingFee;
  final int? durationMinutes;
  final String? marketId;
  final bool isRealRoadRoute;

  const PickedMapLocation({
    required this.address,
    required this.lat,
    required this.lng,
    required this.distanceKm,
    required this.shippingFee,
    this.durationMinutes,
    this.marketId,
    this.isRealRoadRoute = false,
  });
}

/// Bottom sheet chọn vị trí giao hàng kiểu Grab/ShopeeFood:
/// - Bản đồ CartoDB Voyager rõ nét tên đường
/// - Ghim cố định ở tâm bản đồ (kéo bản đồ để chọn chính xác) + chạm nhanh
/// - Thanh tìm kiếm địa chỉ tại Việt Nam + gợi ý tự động
/// - Nút 1 chạm "Vị trí của tôi" (GPS thật + tự chọn chợ gần nhất)
/// - Định tuyến đường thực tế OSRM (km đường đi + ETA + phí ship minh bạch)
Future<PickedMapLocation?> showMapAddressPickerSheet(
  BuildContext context, {
  String marketId = 'C01',
  double? initialLat,
  double? initialLng,
  String? initialAddress,
  GeocodingService? geocodingService,
  LocationService? locationService,
}) async {
  return showModalBottomSheet<PickedMapLocation>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => _MapAddressPickerSheet(
      marketId: marketId,
      initialLat: initialLat,
      initialLng: initialLng,
      initialAddress: initialAddress,
      geocodingService: geocodingService ??
          (isDependencyRegistered<GeocodingService>()
              ? getIt<GeocodingService>()
              : GeocodingService()),
      locationService: locationService ??
          (isDependencyRegistered<LocationService>()
              ? getIt<LocationService>()
              : LocationService()),
    ),
  );
}

class _MapAddressPickerSheet extends StatefulWidget {
  final String marketId;
  final double? initialLat;
  final double? initialLng;
  final String? initialAddress;
  final GeocodingService geocodingService;
  final LocationService locationService;

  const _MapAddressPickerSheet({
    required this.marketId,
    this.initialLat,
    this.initialLng,
    this.initialAddress,
    required this.geocodingService,
    required this.locationService,
  });

  @override
  State<_MapAddressPickerSheet> createState() => _MapAddressPickerSheetState();
}

class _MapAddressPickerSheetState extends State<_MapAddressPickerSheet> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();

  late String _activeMarketId;
  late ({String name, double lat, double lng}) _activeMarket;
  late LatLng _selectedLatLng;

  String _address = '';
  bool _isResolvingAddress = false;
  bool _isLocatingGps = false;
  bool _isSearching = false;
  bool _saveToAddressBook = true;
  String _selectedLabel = 'Nhà riêng';

  List<MapSuggestion> _searchResults = const [];
  RouteResult? _routeResult;
  Timer? _cameraDebounce;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _activeMarketId = kMarketCoordinates.containsKey(widget.marketId)
        ? widget.marketId
        : 'C01';
    _activeMarket = kMarketCoordinates[_activeMarketId]!;
    _selectedLatLng = LatLng(
      widget.initialLat ?? (_activeMarket.lat + 0.008),
      widget.initialLng ?? (_activeMarket.lng + 0.006),
    );
    _address = (widget.initialAddress ?? '').isNotEmpty
        ? widget.initialAddress!
        : 'Kéo bản đồ hoặc gõ địa chỉ để ghim vị trí nhận hàng';
    _refreshRoute();
  }

  @override
  void dispose() {
    _cameraDebounce?.cancel();
    _searchDebounce?.cancel();
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _refreshRoute() async {
    final route = await widget.geocodingService.fetchRoute(
      startLat: _activeMarket.lat,
      startLng: _activeMarket.lng,
      endLat: _selectedLatLng.latitude,
      endLng: _selectedLatLng.longitude,
    );
    if (!mounted) return;
    setState(() => _routeResult = route);
  }

  Future<void> _resolvePoint(LatLng pos, {bool skipGeocode = false}) async {
    setState(() {
      _selectedLatLng = pos;
      if (!skipGeocode) _isResolvingAddress = true;
    });
    unawaited(_refreshRoute());
    if (skipGeocode) return;

    final resolved = await widget.geocodingService
        .reverseGeocode(pos.latitude, pos.longitude);
    if (!mounted) return;
    setState(() {
      _isResolvingAddress = false;
      _address = (resolved != null && resolved.trim().isNotEmpty)
          ? resolved
          : 'Vị trí (${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)})';
    });
  }

  void _onCameraPositionChanged(MapCamera camera, bool hasGesture) {
    final center = camera.center;
    if ((center.latitude - _selectedLatLng.latitude).abs() < 0.00003 &&
        (center.longitude - _selectedLatLng.longitude).abs() < 0.00003) {
      return;
    }
    setState(() {
      _selectedLatLng = center;
      if (hasGesture) {
        _isResolvingAddress = true;
      }
    });
    _cameraDebounce?.cancel();
    _cameraDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _resolvePoint(center);
    });
  }

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    if (query.trim().length < 3) {
      setState(() {
        _isSearching = false;
        _searchResults = const [];
      });
      return;
    }
    setState(() => _isSearching = true);
    _searchDebounce = Timer(const Duration(milliseconds: 400), () async {
      final results = await widget.geocodingService.searchAddress(
        query,
        nearMarket: _activeMarket,
      );
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _searchResults = results;
      });
    });
  }

  void _selectSearchSuggestion(MapSuggestion suggestion) {
    FocusScope.of(context).unfocus();
    final target = LatLng(suggestion.lat, suggestion.lon);
    final nearest = LocationService.findNearestMarket(target.latitude, target.longitude);
    setState(() {
      _activeMarketId = nearest.marketId;
      _activeMarket = nearest.market;
      _address = suggestion.displayName;
      _searchController.text = suggestion.displayName;
      _searchResults = const [];
      _selectedLatLng = target;
    });
    _mapController.move(target, 15.8);
    unawaited(_refreshRoute());
  }

  Future<void> _locateCurrentUser() async {
    setState(() => _isLocatingGps = true);
    final result = await widget.locationService.getCurrentPosition();
    if (!mounted) return;

    if (!result.isSuccess || result.point == null) {
      setState(() => _isLocatingGps = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.orange.shade700,
          content: Text(result.errorMessage ?? 'Không thể lấy vị trí GPS.'),
        ),
      );
      return;
    }

    final pt = result.point!;
    final target = LatLng(pt.lat, pt.lng);
    final nearest = LocationService.findNearestMarket(pt.lat, pt.lng);
    setState(() {
      _isLocatingGps = false;
      _activeMarketId = nearest.marketId;
      _activeMarket = nearest.market;
      _selectedLatLng = target;
      _searchResults = const [];
    });
    _mapController.move(target, 16.0);
    await _resolvePoint(target);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.primaryLight,
        content: Text(
          'Đã định vị GPS • Tự chọn chợ gần nhất: ${nearest.market.name} (${nearest.distanceKm.toStringAsFixed(1)} km)',
        ),
      ),
    );
  }

  Future<void> _confirmLocation(
    double distanceKm,
    double shippingFee,
    int etaMinutes,
    bool isRealRoad,
  ) async {
    if (_saveToAddressBook && isDependencyRegistered<AddressBookService>()) {
      await getIt<AddressBookService>().saveAddress(
        SavedAddress(
          id: 'addr_${DateTime.now().millisecondsSinceEpoch}',
          label: _selectedLabel,
          address: _address,
          lat: _selectedLatLng.latitude,
          lng: _selectedLatLng.longitude,
          marketId: _activeMarketId,
        ),
      );
    }
    if (!mounted) return;
    Navigator.of(context).pop(
      PickedMapLocation(
        address: _address,
        lat: _selectedLatLng.latitude,
        lng: _selectedLatLng.longitude,
        distanceKm: distanceKm,
        shippingFee: shippingFee,
        durationMinutes: etaMinutes,
        marketId: _activeMarketId,
        isRealRoadRoute: isRealRoad,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fallbackKm = GeocodingService.calculateDistanceKm(
      _activeMarket.lat,
      _activeMarket.lng,
      _selectedLatLng.latitude,
      _selectedLatLng.longitude,
    );
    final distanceKm = _routeResult?.distanceKm ?? fallbackKm;
    final etaMinutes =
        _routeResult?.durationMinutes ?? (distanceKm * 4 + 4).round().clamp(4, 90);
    final isRealRoad = _routeResult?.isRealRoadRoute ?? false;
    final routePoints = _routeResult?.points ??
        [LatLng(_activeMarket.lat, _activeMarket.lng), _selectedLatLng];
    final shippingFee = GeocodingService.calculateShippingFee(
      distanceKm: distanceKm,
      isMarketPickup: false,
    );

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.88,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.map_rounded,
                    color: AppColors.primaryLight,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Chọn vị trí giao (${_activeMarket.name})',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.forestInk,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // Thanh tìm kiếm địa chỉ Việt Nam
              TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                decoration: InputDecoration(
                  hintText: 'Tìm tên đường, phường, số nhà (Việt Nam)...',
                  hintStyle: const TextStyle(fontSize: 13),
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _isSearching
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : (_searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchResults = const []);
                              },
                            )
                          : null),
                  filled: true,
                  fillColor: context.subtleCardBg,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              if (_searchResults.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  constraints: const BoxConstraints(maxHeight: 150),
                  decoration: BoxDecoration(
                    color: context.cardBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.subtleBorder),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _searchResults.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (ctx, idx) {
                      final item = _searchResults[idx];
                      return ListTile(
                        dense: true,
                        leading: const Icon(
                          Icons.location_on_outlined,
                          color: AppColors.primaryLight,
                          size: 18,
                        ),
                        title: Text(
                          item.displayName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        onTap: () => _selectSearchSuggestion(item),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 8),
              // Bản đồ với ghim cố định ở tâm kiểu Grab
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: _selectedLatLng,
                          initialZoom: 14.8,
                          onPositionChanged: _onCameraPositionChanged,
                          onTap: (_, latLng) {
                            _mapController.move(latLng, _mapController.camera.zoom);
                            _resolvePoint(latLng);
                          },
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: kCartoVoyagerTileUrl,
                            subdomains: kCartoTileSubdomains,
                            userAgentPackageName: kMapUserAgentPackage,
                          ),
                          PolylineLayer(
                            polylines: [
                              Polyline(
                                points: routePoints,
                                color: isRealRoad
                                    ? const Color(0xFF059669)
                                    : AppColors.primaryLight.withValues(alpha: 0.75),
                                strokeWidth: 4.5,
                              ),
                            ],
                          ),
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: LatLng(_activeMarket.lat, _activeMarket.lng),
                                width: 42,
                                height: 42,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: AppColors.accentOrange,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2.5,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.2),
                                        blurRadius: 6,
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.storefront,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      // Ghim cố định ở tâm bản đồ (kiểu Grab)
                      IgnorePointer(
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.forestInk,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  _isResolvingAddress
                                      ? 'Đang lấy địa chỉ...'
                                      : 'Kéo bản đồ để ghim',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.location_on,
                                color: Color(0xFFDC2626),
                                size: 44,
                              ),
                              const SizedBox(height: 18),
                            ],
                          ),
                        ),
                      ),
                      // Nút 1 chạm "Vị trí của tôi"
                      Positioned(
                        right: 12,
                        bottom: 12,
                        child: FloatingActionButton.extended(
                          heroTag: 'buyer_map_my_location',
                          onPressed: _isLocatingGps ? null : _locateCurrentUser,
                          backgroundColor: context.cardBg,
                          foregroundColor: context.colorScheme.primary,
                          elevation: 3,
                          icon: _isLocatingGps
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.my_location_rounded, size: 19),
                          label: const Text(
                            'Vị trí của tôi',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Thẻ thông tin khoảng cách đường đi + ETA + phí ship
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: context.mintPillBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.subtleBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.pin_drop_outlined,
                          size: 18,
                          color: context.colorScheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _isResolvingAddress
                                ? 'Đang xác định tên đường...'
                                : _address,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: context.inkPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            '${distanceKm.toStringAsFixed(1)} km • ~$etaMinutes phút (${isRealRoad ? 'Đường thực tế' : 'Ước tính'})',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: context.inkPrimary,
                            ),
                          ),
                        ),
                        Text(
                          'Ship: ${PriceFormatter.formatPrice(shippingFee)}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.accentOrange,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        SizedBox(
                          height: 24,
                          width: 24,
                          child: Checkbox(
                            value: _saveToAddressBook,
                            activeColor: context.colorScheme.primary,
                            onChanged: (v) => setState(
                              () => _saveToAddressBook = v ?? true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Lưu sổ địa chỉ:',
                          style: TextStyle(fontSize: 12, color: context.inkSecondary),
                        ),
                        const SizedBox(width: 6),
                        for (final label in const ['Nhà riêng', 'Công ty', 'Khác'])
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(label),
                              selected: _selectedLabel == label,
                              visualDensity: VisualDensity.compact,
                              labelStyle: TextStyle(
                                fontSize: 11,
                                color: _selectedLabel == label
                                    ? Colors.white
                                    : context.inkPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                              selectedColor: context.colorScheme.primary,
                              onSelected: (_) =>
                                  setState(() => _selectedLabel = label),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: () => _confirmLocation(
                  distanceKm,
                  shippingFee,
                  etaMinutes,
                  isRealRoad,
                ),
                icon: const Icon(Icons.check_circle_outline, color: Colors.white),
                label: const Text(
                  'Xác nhận vị trí giao hàng',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryLight,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
