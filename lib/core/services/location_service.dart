import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'geocoding_service.dart';

/// Tọa độ GPS thực tế từ thiết bị.
class LocationPoint {
  final double lat;
  final double lng;
  final double? accuracy;

  const LocationPoint({
    required this.lat,
    required this.lng,
    this.accuracy,
  });
}

/// Kết quả định vị GPS với thông báo lỗi tiếng Việt rõ ràng.
class LocationResult {
  final LocationPoint? point;
  final String? errorMessage;

  const LocationResult._({this.point, this.errorMessage});

  factory LocationResult.success(LocationPoint point) =>
      LocationResult._(point: point);

  factory LocationResult.failure(String message) =>
      LocationResult._(errorMessage: message);

  bool get isSuccess => point != null;
}

/// Chợ gần nhất tính theo tọa độ hiện tại.
class NearestMarketResult {
  final String marketId;
  final ({String name, double lat, double lng}) market;
  final double distanceKm;

  const NearestMarketResult({
    required this.marketId,
    required this.market,
    required this.distanceKm,
  });
}

/// Service bọc Geolocator với kiểm tra quyền an toàn trên Android / iOS / Web.
class LocationService {
  final Future<bool> Function() _isLocationServiceEnabled;
  final Future<LocationPermission> Function() _checkPermission;
  final Future<LocationPermission> Function() _requestPermission;
  final Future<LocationPoint> Function() _getCurrentPoint;
  final Stream<LocationPoint> Function({int distanceFilter}) _getPointStream;

  LocationService({
    Future<bool> Function()? isLocationServiceEnabled,
    Future<LocationPermission> Function()? checkPermission,
    Future<LocationPermission> Function()? requestPermission,
    Future<LocationPoint> Function()? getCurrentPoint,
    Stream<LocationPoint> Function({int distanceFilter})? getPointStream,
  })  : _isLocationServiceEnabled =
            isLocationServiceEnabled ?? Geolocator.isLocationServiceEnabled,
        _checkPermission = checkPermission ?? Geolocator.checkPermission,
        _requestPermission = requestPermission ?? Geolocator.requestPermission,
        _getCurrentPoint = getCurrentPoint ?? _defaultGetCurrentPoint,
        _getPointStream = getPointStream ?? _defaultGetPointStream;

  static Future<LocationPoint> _defaultGetCurrentPoint() async {
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 12),
      ),
    );
    return LocationPoint(
      lat: pos.latitude,
      lng: pos.longitude,
      accuracy: pos.accuracy,
    );
  }

  static Stream<LocationPoint> _defaultGetPointStream({
    int distanceFilter = 15,
  }) {
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilter,
      ),
    ).map(
      (pos) => LocationPoint(
        lat: pos.latitude,
        lng: pos.longitude,
        accuracy: pos.accuracy,
      ),
    );
  }

  /// Lấy vị trí hiện tại một lần (tự xin quyền nếu chưa cấp).
  Future<LocationResult> getCurrentPosition() async {
    try {
      final serviceEnabled = await _isLocationServiceEnabled();
      if (!serviceEnabled) {
        return LocationResult.failure(
          'Vui lòng bật GPS / Dịch vụ định vị trên thiết bị.',
        );
      }

      var permission = await _checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await _requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return LocationResult.failure(
          'Bạn chưa cấp quyền vị trí cho DNGO.',
        );
      }
      if (permission == LocationPermission.deniedForever) {
        return LocationResult.failure(
          'Quyền vị trí đã bị từ chối vĩnh viễn. Vui lòng bật lại trong Cài đặt.',
        );
      }

      final point = await _getCurrentPoint();
      return LocationResult.success(point);
    } on TimeoutException {
      return LocationResult.failure(
        'Quá thời gian chờ tín hiệu GPS. Vui lòng thử lại ở nơi thoáng hơn.',
      );
    } catch (e) {
      return LocationResult.failure('Không thể lấy vị trí hiện tại: $e');
    }
  }

  /// Luồng cập nhật vị trí GPS liên tục (dành cho Shipper phát GPS trực tiếp).
  Stream<LocationPoint> getPositionStream({int distanceFilter = 15}) =>
      _getPointStream(distanceFilter: distanceFilter);

  /// Tìm chợ gần nhất trong danh sách chợ DNGO.
  static NearestMarketResult findNearestMarket(double lat, double lng) {
    String bestId = kMarketCoordinates.keys.first;
    var bestMarket = kMarketCoordinates[bestId]!;
    double bestDist = double.infinity;

    for (final entry in kMarketCoordinates.entries) {
      final d = GeocodingService.calculateDistanceKm(
        lat,
        lng,
        entry.value.lat,
        entry.value.lng,
      );
      if (d < bestDist) {
        bestDist = d;
        bestId = entry.key;
        bestMarket = entry.value;
      }
    }

    return NearestMarketResult(
      marketId: bestId,
      market: bestMarket,
      distanceKm: bestDist,
    );
  }
}
