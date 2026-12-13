import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../../../../../core/config/firebase_bootstrap.dart';
import '../../../../../../core/dependency/injection.dart';
import '../../../../../../core/services/geocoding_service.dart';
import '../../../../../../core/services/order_service.dart';
import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/widgets/smart_image.dart';

/// Card bản đồ theo dõi lộ trình Shipper realtime (CartoDB Voyager + OSRM đường đi thực tế)
/// và hiển thị ảnh bằng chứng giao hàng (Proof of Delivery).
class LiveShipperMapCard extends StatefulWidget {
  final String orderId;
  final String marketId;
  final String? shipperName;
  final double? initialShipperLat;
  final double? initialShipperLng;
  final double? deliveryLat;
  final double? deliveryLng;
  final String? proofImageUrl;
  final String status;

  const LiveShipperMapCard({
    super.key,
    required this.orderId,
    this.marketId = 'C01',
    this.shipperName,
    this.initialShipperLat,
    this.initialShipperLng,
    this.deliveryLat,
    this.deliveryLng,
    this.proofImageUrl,
    required this.status,
  });

  @override
  State<LiveShipperMapCard> createState() => _LiveShipperMapCardState();
}

class _LiveShipperMapCardState extends State<LiveShipperMapCard> {
  String _lastRouteKey = '';
  RouteResult? _roadRoute;

  GeocodingService get _geocoding =>
      isDependencyRegistered<GeocodingService>()
          ? getIt<GeocodingService>()
          : GeocodingService();

  void _ensureRouteFetched(LatLng shipperPoint, LatLng destPoint) {
    final key =
        '${shipperPoint.latitude.toStringAsFixed(4)},${shipperPoint.longitude.toStringAsFixed(4)}->${destPoint.latitude.toStringAsFixed(4)},${destPoint.longitude.toStringAsFixed(4)}';
    if (key == _lastRouteKey) return;
    _lastRouteKey = key;

    unawaited(
      _geocoding
          .fetchRoute(
            startLat: shipperPoint.latitude,
            startLng: shipperPoint.longitude,
            endLat: destPoint.latitude,
            endLng: destPoint.longitude,
          )
          .then((result) {
        if (!mounted) return;
        setState(() => _roadRoute = result);
      }),
    );
  }

  OrderService get _orderService =>
      isDependencyRegistered<OrderService>()
          ? getIt<OrderService>()
          : OrderService();

  @override
  Widget build(BuildContext context) {
    if (!FirebaseBootstrap.isInitialized) {
      return _buildCard(
        context,
        shipperLat: widget.initialShipperLat,
        shipperLng: widget.initialShipperLng,
        destLat: widget.deliveryLat,
        destLng: widget.deliveryLng,
        proofUrl: widget.proofImageUrl,
        liveStatus: widget.status,
      );
    }

    return StreamBuilder<OrderLiveTrackingData?>(
      stream: _orderService.watchOrderLiveTracking(widget.orderId),
      builder: (context, snapshot) {
        final live = snapshot.data;
        final liveShipLat = live?.shipperLat ?? widget.initialShipperLat;
        final liveShipLng = live?.shipperLng ?? widget.initialShipperLng;
        final liveDestLat = live?.deliveryLat ?? widget.deliveryLat;
        final liveDestLng = live?.deliveryLng ?? widget.deliveryLng;
        final liveProof = live?.proofImageUrl ?? widget.proofImageUrl;
        final liveStatus = live?.status ?? widget.status;

        return _buildCard(
          context,
          shipperLat: liveShipLat,
          shipperLng: liveShipLng,
          destLat: liveDestLat,
          destLng: liveDestLng,
          proofUrl: liveProof,
          liveStatus: liveStatus,
        );
      },
    );
  }

  Widget _buildCard(
    BuildContext context, {
    double? shipperLat,
    double? shipperLng,
    double? destLat,
    double? destLng,
    String? proofUrl,
    required String liveStatus,
  }) {
    final market =
        kMarketCoordinates[widget.marketId] ?? kMarketCoordinates['C01']!;
    final marketPoint = LatLng(market.lat, market.lng);
    final destPoint = LatLng(
      destLat ?? (market.lat + 0.012),
      destLng ?? (market.lng + 0.010),
    );
    final shipperPoint = LatLng(
      shipperLat ?? ((marketPoint.latitude + destPoint.latitude) / 2),
      shipperLng ?? ((marketPoint.longitude + destPoint.longitude) / 2),
    );

    _ensureRouteFetched(shipperPoint, destPoint);

    final fallbackKm = GeocodingService.calculateDistanceKm(
      shipperPoint.latitude,
      shipperPoint.longitude,
      destPoint.latitude,
      destPoint.longitude,
    );
    final remainingKm = _roadRoute?.distanceKm ?? fallbackKm;
    final etaMinutes = _roadRoute?.durationMinutes ??
        (fallbackKm * 4 + 3).round().clamp(3, 45);
    final shipToDestPoints =
        _roadRoute?.points ?? [shipperPoint, destPoint];

    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? cs.outlineVariant : AppColors.mintBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.delivery_dining_rounded, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  liveStatus == 'da_giao' || liveStatus == 'hoan_thanh'
                      ? 'Lộ trình & Bằng chứng giao hàng'
                      : 'Theo dõi Shipper trực tiếp',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: cs.onSurface,
                  ),
                ),
              ),
              if (liveStatus != 'da_giao' && liveStatus != 'hoan_thanh')
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.accentOrangeSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Còn ~${remainingKm.toStringAsFixed(1)} km • ~$etaMinutes phút',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.accentOrange,
                    ),
                  ),
                ),
            ],
          ),
          if (widget.shipperName != null && widget.shipperName!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Shipper phụ trách: ${widget.shipperName}',
              style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            height: 200,
            child: RepaintBoundary(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: FlutterMap(
                options: MapOptions(
                  initialCenter: shipperPoint,
                  initialZoom: 13.8,
                ),
                children: [
                  TileLayer(
                    urlTemplate: kCartoVoyagerTileUrl,
                    subdomains: kCartoTileSubdomains,
                    userAgentPackageName: kMapUserAgentPackage,
                  ),
                  PolylineLayer(
                    polylines: [
                      // Đoạn Chợ -> Shipper (đã đi qua)
                      Polyline(
                        points: [marketPoint, shipperPoint],
                        color: AppColors.primaryLight.withValues(alpha: 0.38),
                        strokeWidth: 3.5,
                      ),
                      // Đoạn Shipper -> Điểm giao (OSRM đường bộ thực tế)
                      Polyline(
                        points: shipToDestPoints,
                        color: const Color(0xFF059669),
                        strokeWidth: 4.5,
                      ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: marketPoint,
                        width: 36,
                        height: 36,
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.accentOrange,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: const Icon(Icons.storefront,
                              color: Colors.white, size: 18),
                        ),
                      ),
                      Marker(
                        point: shipperPoint,
                        width: 40,
                        height: 40,
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2.5),
                          ),
                          child: const Icon(Icons.two_wheeler,
                              color: Colors.white, size: 22),
                        ),
                      ),
                      Marker(
                        point: destPoint,
                        width: 40,
                        height: 40,
                        child: const Icon(Icons.location_on,
                            color: Color(0xFFDC2626), size: 36),
                      ),
                    ],
                  ),
                  ],
                ),
              ),
            ),
          ),
          if (proofUrl != null && proofUrl.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'Ảnh bằng chứng đã giao tận tay:',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.forestInk,
              ),
            ),
            const SizedBox(height: 6),
            SmartImage(
              source: proofUrl,
              height: 140,
              width: double.infinity,
              borderRadius: BorderRadius.circular(12),
            ),
          ],
        ],
      ),
    );
  }
}
