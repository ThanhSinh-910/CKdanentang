import 'package:flutter/material.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/services/address_book_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../buyer/payment/presentation/widgets/address_book_sheet.dart';

/// Màn hình **007 • Sổ địa chỉ** đồng bộ Figma `week-7`.
class AddressBookScreen extends StatelessWidget {
  const AddressBookScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final service = isDependencyRegistered<AddressBookService>()
        ? getIt<AddressBookService>()
        : null;
    final primary = context.colorScheme.primary;

    return Scaffold(
      backgroundColor: context.canvasBg,
      appBar: AppBar(
        backgroundColor: context.canvasBg,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'Sổ địa chỉ',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: context.inkPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Thêm / Chọn địa chỉ',
            onPressed: () => showAddressBookSheet(context),
            icon: Icon(Icons.add_circle_outline_rounded, color: primary),
          ),
        ],
      ),
      body: service == null
          ? Center(
              child: Text(
                'Sổ địa chỉ chưa sẵn sàng.',
                style: TextStyle(color: context.inkSecondary),
              ),
            )
          : ValueListenableBuilder<List<SavedAddress>>(
              valueListenable: service.addressesNotifier,
              builder: (context, items, _) {
                if (items.isEmpty) {
                  return Center(
                    child: ElevatedButton.icon(
                      onPressed: () => showAddressBookSheet(context),
                      icon: const Icon(Icons.add_location_alt_outlined),
                      label: const Text('Thêm địa chỉ giao hàng'),
                    ),
                  );
                }
                final activeId = service.activeAddressNotifier.value?.id;
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final addr = items[index];
                    final isActive = addr.id == activeId || addr.isDefault;
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: context.cardBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isActive ? primary : context.subtleBorder,
                          width: isActive ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: context.mintPillBg,
                            child: Icon(
                              Icons.location_on_outlined,
                              color: primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      addr.label,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: context.inkPrimary,
                                      ),
                                    ),
                                    if (isActive) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: context.mintPillBg,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          'Đang chọn',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: primary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  addr.address,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: context.inkSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Đặt làm mặc định',
                            onPressed: () => service.setActiveAddress(addr),
                            icon: Icon(
                              isActive
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked,
                              color: isActive ? primary : context.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
