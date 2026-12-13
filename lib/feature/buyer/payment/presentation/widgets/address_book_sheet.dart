import 'package:flutter/material.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/services/address_book_service.dart';
import '../../../../../core/services/geocoding_service.dart';
import '../../../../../core/services/location_service.dart';
import '../../../../../core/theme/app_colors.dart';
import 'map_address_picker_sheet.dart';

/// Bottom sheet Sổ địa chỉ & Chọn vị trí giao hàng nhanh (GPS + Map + Địa chỉ đã lưu).
Future<SavedAddress?> showAddressBookSheet(BuildContext context) async {
  return showModalBottomSheet<SavedAddress>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => const _AddressBookSheet(),
  );
}

class _AddressBookSheet extends StatefulWidget {
  const _AddressBookSheet();

  @override
  State<_AddressBookSheet> createState() => _AddressBookSheetState();
}

class _AddressBookSheetState extends State<_AddressBookSheet> {
  bool _locating = false;

  AddressBookService? get _book =>
      isDependencyRegistered<AddressBookService>()
          ? getIt<AddressBookService>()
          : null;

  LocationService get _locationService =>
      isDependencyRegistered<LocationService>()
          ? getIt<LocationService>()
          : LocationService();

  GeocodingService get _geocodingService =>
      isDependencyRegistered<GeocodingService>()
          ? getIt<GeocodingService>()
          : GeocodingService();

  Future<void> _useCurrentGps() async {
    setState(() => _locating = true);
    final res = await _locationService.getCurrentPosition();
    if (!mounted) return;
    if (!res.isSuccess || res.point == null) {
      setState(() => _locating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.orange.shade700,
          content: Text(res.errorMessage ?? 'Không thể định vị GPS.'),
        ),
      );
      return;
    }

    final pt = res.point!;
    final nearest = LocationService.findNearestMarket(pt.lat, pt.lng);
    final textAddress =
        await _geocodingService.reverseGeocode(pt.lat, pt.lng) ??
            'Vị trí GPS (${pt.lat.toStringAsFixed(4)}, ${pt.lng.toStringAsFixed(4)})';
    final saved = SavedAddress(
      id: 'gps_${DateTime.now().millisecondsSinceEpoch}',
      label: 'Vị trí GPS',
      address: textAddress,
      lat: pt.lat,
      lng: pt.lng,
      marketId: nearest.marketId,
    );
    await _book?.saveAddress(saved);
    if (!mounted) return;
    setState(() => _locating = false);
    Navigator.of(context).pop(saved);
  }

  Future<void> _pickOnMap() async {
    final active = _book?.getActiveAddress();
    final picked = await showMapAddressPickerSheet(
      context,
      marketId: active?.marketId ?? 'C01',
      initialLat: active?.lat,
      initialLng: active?.lng,
      initialAddress: active?.address,
    );
    if (!mounted || picked == null) return;
    final activeAfter = _book?.getActiveAddress();
    Navigator.of(context).pop(
      activeAfter ??
          SavedAddress(
            id: 'map_${DateTime.now().millisecondsSinceEpoch}',
            label: 'Địa chỉ đã ghim',
            address: picked.address,
            lat: picked.lat,
            lng: picked.lng,
            marketId: picked.marketId ?? 'C01',
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final book = _book;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.location_on_rounded, color: AppColors.primaryLight),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Sổ địa chỉ & Chợ gần bạn',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.forestInk,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _locating ? null : _useCurrentGps,
                    icon: _locating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location_rounded, size: 18),
                    label: Text(_locating ? 'Đang định vị...' : 'Dùng GPS ngay'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryLight,
                      side: const BorderSide(color: AppColors.primaryLight),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _pickOnMap,
                    icon: const Icon(Icons.map_outlined, size: 18, color: Colors.white),
                    label: const Text(
                      'Ghim bản đồ',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryLight,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (book != null)
              ValueListenableBuilder<List<SavedAddress>>(
                valueListenable: book.addressesNotifier,
                builder: (context, items, _) {
                  if (items.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.mintSurface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Chưa có địa chỉ nào được lưu. Bấm "Dùng GPS ngay" hoặc "Ghim bản đồ" để lưu địa chỉ giao hàng nhanh.',
                        style: TextStyle(fontSize: 12.5, color: Colors.black54),
                      ),
                    );
                  }
                  final activeId = book.activeAddressNotifier.value?.id;
                  return ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 260),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) {
                        final addr = items[i];
                        final isActive = addr.id == activeId;
                        final marketName =
                            kMarketCoordinates[addr.marketId]?.name ?? 'Chợ DNGO';
                        return InkWell(
                          onTap: () async {
                            await book.setActiveAddress(addr);
                            if (ctx.mounted) Navigator.of(ctx).pop(addr);
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: isActive
                                  ? AppColors.mintSurface
                                  : Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isActive
                                    ? AppColors.primaryLight
                                    : Colors.grey.shade200,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isActive
                                      ? Icons.check_circle
                                      : Icons.location_on_outlined,
                                  color: isActive
                                      ? AppColors.primaryLight
                                      : Colors.black54,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${addr.label} • $marketName',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          color: AppColors.forestInk,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        addr.address,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.black54,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                    color: Colors.grey,
                                  ),
                                  onPressed: () => book.deleteAddress(addr.id),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
