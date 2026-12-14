import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';

class MarketOption {
  final String id;
  final String name;
  final String district;
  final String hours;
  final String distance;
  final int stallCount;

  const MarketOption({
    required this.id,
    required this.name,
    required this.district,
    required this.hours,
    required this.distance,
    required this.stallCount,
  });
}

/// Quản lý khu chợ đang chọn trong phiên người mua.
class MarketSessionController {
  static final ValueNotifier<MarketOption> activeMarket =
      ValueNotifier<MarketOption>(defaultMarkets.first);

  static const List<MarketOption> defaultMarkets = [
    MarketOption(
      id: 'DN01',
      name: 'Chợ Hàn',
      district: 'Hải Châu, Đà Nẵng',
      hours: '05:30 – 19:00',
      distance: '1,2 km',
      stallCount: 128,
    ),
    MarketOption(
      id: 'DN02',
      name: 'Chợ Cồn',
      district: 'Thanh Khê, Đà Nẵng',
      hours: '05:00 – 18:30',
      distance: '2,4 km',
      stallCount: 214,
    ),
    MarketOption(
      id: 'DN03',
      name: 'Chợ Bắc Mỹ An',
      district: 'Ngũ Hành Sơn, Đà Nẵng',
      hours: '05:30 – 18:00',
      distance: '3,8 km',
      stallCount: 96,
    ),
    MarketOption(
      id: 'C01',
      name: 'Chợ Bến Thành',
      district: 'Quận 1, TP. Hồ Chí Minh',
      hours: '06:00 – 19:30',
      distance: '1,8 km',
      stallCount: 185,
    ),
  ];

  static Future<MarketOption?> showPicker(BuildContext context) {
    return showModalBottomSheet<MarketOption>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => const _MarketPickerSheet(),
    );
  }
}

class _MarketPickerSheet extends StatelessWidget {
  const _MarketPickerSheet();

  @override
  Widget build(BuildContext context) {
    final current = MarketSessionController.activeMarket.value;
    final primary = context.colorScheme.primary;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: context.subtleBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Chọn chợ truyền thống',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: context.inkPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Giá nguyên liệu, sạp hàng và phí giao sẽ đồng bộ theo khu chợ đang chọn.',
              style: TextStyle(fontSize: 13, color: context.inkSecondary),
            ),
            const SizedBox(height: 14),
            ...MarketSessionController.defaultMarkets.map((market) {
              final selected = market.id == current.id;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  onTap: () {
                    MarketSessionController.activeMarket.value = market;
                    Navigator.pop(context, market);
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: selected ? context.mintPillBg : context.subtleCardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: selected ? primary : context.subtleBorder,
                        width: selected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor:
                              selected ? primary : context.cardBg,
                          child: Icon(
                            Icons.store_mall_directory_rounded,
                            color: selected ? Colors.white : primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                market.name,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: context.inkPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${market.district} • ${market.distance} • ${market.stallCount} sạp',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.inkSecondary,
                                ),
                              ),
                              Text(
                                'Mở cửa: ${market.hours}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (selected)
                          Icon(Icons.check_circle_rounded, color: primary)
                        else
                          Icon(
                            Icons.radio_button_unchecked,
                            color: context.inkSecondary,
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
