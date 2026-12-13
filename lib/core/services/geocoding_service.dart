import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import '../dependency/injection.dart';
import 'api_service.dart';

/// Tile bản đồ CartoDB Voyager hiện đại, rõ nét tên đường Việt Nam (miễn phí).
const String kCartoVoyagerTileUrl =
    'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}@2x.png';
const List<String> kCartoTileSubdomains = ['a', 'b', 'c', 'd'];
const String kMapUserAgentPackage = 'com.dngo.market';

/// Tọa độ chuẩn các chợ DNGO dùng để tính khoảng cách giao hàng.
const Map<String, ({String name, double lat, double lng})> kMarketCoordinates = {
  'C01': (name: 'Chợ Bến Thành', lat: 10.7725, lng: 106.6980),
  'DN01': (name: 'Chợ Hàn', lat: 16.0680, lng: 108.2244),
  'DN02': (name: 'Chợ Bắc Mỹ An', lat: 16.0487, lng: 108.2414),
};

/// Kết quả định tuyến giữa 2 điểm (OSRM đường thực tế hoặc fallback đường chim bay).
class RouteResult {
  final List<LatLng> points;
  final double distanceKm;
  final int durationMinutes;
  final bool isRealRoadRoute;

  const RouteResult({
    required this.points,
    required this.distanceKm,
    required this.durationMinutes,
    required this.isRealRoadRoute,
  });
}

/// Service gợi ý địa chỉ, reverse-geocode (Goong tùy chọn hoặc OSM Nominatim),
/// định tuyến đường thực tế OSRM và tính phí giao theo km.
class GeocodingService {
  static const String _baseUrl = 'https://nominatim.openstreetmap.org/search';
  static const String _reverseUrl = 'https://nominatim.openstreetmap.org/reverse';
  static const String _osrmBaseUrl =
      'https://router.project-osrm.org/route/v1/driving';
  static const String _goongApiKey = String.fromEnvironment('GOONG_API_KEY');

  final ApiService? _apiService;
  final Dio? _dioOverride;

  GeocodingService({ApiService? apiService, Dio? dio})
      : _apiService = apiService ??
            (isDependencyRegistered<ApiService>() ? getIt<ApiService>() : null),
        _dioOverride = dio;

  Dio get _dio => _dioOverride ?? _apiService?.dio ?? Dio();

  /// Tính khoảng cách đường chim bay (km) giữa 2 tọa độ bằng latlong2.
  static double calculateDistanceKm(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const distance = Distance();
    final km = distance.as(
      LengthUnit.Kilometer,
      LatLng(lat1, lng1),
      LatLng(lat2, lng2),
    );
    return (km * 10).round() / 10.0;
  }

  /// Tính phí ship minh bạch theo km:
  /// - Nhận tại chợ: 0đ
  /// - Giao tận nơi: <= 2km là 12.000đ, mỗi km tiếp theo +4.000đ, tối đa 45.000đ.
  static double calculateShippingFee({
    required double distanceKm,
    required bool isMarketPickup,
  }) {
    if (isMarketPickup) return 0;
    final safeKm = distanceKm < 0 ? 0.0 : distanceKm;
    if (safeKm <= 2.0) return 12000;
    final extraKm = (safeKm - 2.0).ceil();
    final fee = 12000.0 + extraKm * 4000.0;
    return math.min(45000.0, fee);
  }

  /// Tạo URL mở ứng dụng Google Maps chỉ đường từ tọa độ chính xác hoặc địa chỉ chữ.
  static String buildGoogleMapsDirUrl({
    double? lat,
    double? lng,
    required String fallbackAddress,
  }) {
    final destination = (lat != null && lng != null)
        ? '$lat,$lng'
        : fallbackAddress.trim();
    return Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': destination,
      'travelmode': 'driving',
    }).toString();
  }

  /// Lấy lộ trình đường bộ thực tế bằng OSRM (miễn phí). Fallback về đường chim bay khi lỗi mạng.
  Future<RouteResult> fetchRoute({
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) async {
    final fallbackKm = calculateDistanceKm(startLat, startLng, endLat, endLng);
    final fallbackResult = RouteResult(
      points: [LatLng(startLat, startLng), LatLng(endLat, endLng)],
      distanceKm: fallbackKm,
      durationMinutes: (fallbackKm * 4 + 4).round().clamp(5, 90),
      isRealRoadRoute: false,
    );

    if (fallbackKm < 0.03) {
      return RouteResult(
        points: [LatLng(startLat, startLng), LatLng(endLat, endLng)],
        distanceKm: fallbackKm,
        durationMinutes: 3,
        isRealRoadRoute: true,
      );
    }

    try {
      // OSRM bắt buộc thứ tự lng,lat
      final url =
          '$_osrmBaseUrl/$startLng,$startLat;$endLng,$endLat?overview=full&geometries=geojson';
      final response = await _dio.get(
        url,
        options: Options(
          sendTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 6),
        ),
      );
      final data = response.data;
      if (data is Map &&
          data['code'] == 'Ok' &&
          data['routes'] is List &&
          (data['routes'] as List).isNotEmpty) {
        final route = (data['routes'] as List).first as Map;
        final rawDistM = (route['distance'] as num?)?.toDouble() ?? 0.0;
        final rawDurSec = (route['duration'] as num?)?.toDouble() ?? 0.0;
        final coords =
            route['geometry']?['coordinates'] as List<dynamic>? ?? const [];

        final polyline = <LatLng>[];
        for (final item in coords) {
          if (item is List && item.length >= 2) {
            final lng = (item[0] as num).toDouble();
            final lat = (item[1] as num).toDouble();
            polyline.add(LatLng(lat, lng));
          }
        }
        if (polyline.length >= 2) {
          final roadKm = rawDistM > 0
              ? ((rawDistM / 1000.0) * 10).round() / 10.0
              : fallbackKm;
          final mins = rawDurSec > 0
              ? (rawDurSec / 60.0).ceil().clamp(3, 180)
              : fallbackResult.durationMinutes;
          return RouteResult(
            points: polyline,
            distanceKm: roadKm,
            durationMinutes: mins,
            isRealRoadRoute: true,
          );
        }
      }
      return fallbackResult;
    } catch (e) {
      debugPrint('⚠️ [GEOCODING] OSRM fallback to straight line: $e');
      return fallbackResult;
    }
  }

  /// Search for address suggestions based on a query string (tối ưu tại Việt Nam & ưu tiên quanh chợ).
  Future<List<MapSuggestion>> searchAddress(
    String query, {
    ({String name, double lat, double lng})? nearMarket,
  }) async {
    final trimmed = query.trim();
    if (trimmed.length < 3) return [];

    if (_goongApiKey.isNotEmpty) {
      final goongResults = await _searchViaGoong(trimmed, nearMarket: nearMarket);
      if (goongResults.isNotEmpty) return goongResults;
    }

    try {
      final params = <String, dynamic>{
        'q': trimmed,
        'format': 'json',
        'limit': 5,
        'addressdetails': 1,
        'countrycodes': 'vn',
        'accept-language': 'vi',
      };
      if (nearMarket != null) {
        final left = (nearMarket.lng - 0.25).toStringAsFixed(4);
        final top = (nearMarket.lat + 0.25).toStringAsFixed(4);
        final right = (nearMarket.lng + 0.25).toStringAsFixed(4);
        final bottom = (nearMarket.lat - 0.25).toStringAsFixed(4);
        params['viewbox'] = '$left,$top,$right,$bottom';
      }

      final response = await _dio.get(
        _baseUrl,
        queryParameters: params,
        options: kIsWeb
            ? null
            : Options(
                headers: {
                  'User-Agent': 'DNGO-Mobile-App/1.0',
                },
              ),
      );

      final List<dynamic> data = response.data as List<dynamic>;
      return data
          .map((item) => MapSuggestion.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('❌ [GEOCODING] Error: $e');
      return [];
    }
  }

  Future<List<MapSuggestion>> _searchViaGoong(
    String query, {
    ({String name, double lat, double lng})? nearMarket,
  }) async {
    try {
      final params = <String, dynamic>{
        'api_key': _goongApiKey,
        'input': query,
        'limit': 5,
        if (nearMarket != null) 'location': '${nearMarket.lat},${nearMarket.lng}',
      };
      final autoRes = await _dio.get(
        'https://rsapi.goong.io/Place/AutoComplete',
        queryParameters: params,
      );
      final preds =
          (autoRes.data?['predictions'] as List<dynamic>?) ?? const [];
      final suggestions = <MapSuggestion>[];
      for (final p in preds.take(4)) {
        final placeId = p['place_id']?.toString() ?? '';
        final desc = p['description']?.toString() ?? '';
        if (placeId.isEmpty) continue;
        final detail = await _dio.get(
          'https://rsapi.goong.io/Place/Detail',
          queryParameters: {'api_key': _goongApiKey, 'place_id': placeId},
        );
        final loc = detail.data?['result']?['geometry']?['location'];
        if (loc is Map) {
          final lat = (loc['lat'] as num?)?.toDouble();
          final lng = (loc['lng'] as num?)?.toDouble();
          if (lat != null && lng != null) {
            suggestions.add(
              MapSuggestion(displayName: desc, lat: lat, lon: lng),
            );
          }
        }
      }
      return suggestions;
    } catch (e) {
      debugPrint('⚠️ [GEOCODING] Goong fallback to Nominatim: $e');
      return [];
    }
  }

  /// Reverse-geocode từ tọa độ bản đồ sang địa chỉ tiếng Việt.
  Future<String?> reverseGeocode(double lat, double lng) async {
    if (_goongApiKey.isNotEmpty) {
      try {
        final res = await _dio.get(
          'https://rsapi.goong.io/Geocode',
          queryParameters: {
            'api_key': _goongApiKey,
            'latlng': '$lat,$lng',
          },
        );
        final results = (res.data?['results'] as List<dynamic>?) ?? const [];
        if (results.isNotEmpty) {
          final formatted = results.first['formatted_address']?.toString();
          if (formatted != null && formatted.isNotEmpty) return formatted;
        }
      } catch (_) {}
    }

    try {
      final response = await _dio.get(
        _reverseUrl,
        queryParameters: {
          'lat': lat,
          'lon': lng,
          'format': 'json',
          'accept-language': 'vi',
        },
        options: kIsWeb
            ? null
            : Options(
                headers: {
                  'User-Agent': 'DNGO-Mobile-App/1.0',
                },
              ),
      );
      if (response.data is Map && response.data['display_name'] != null) {
        return response.data['display_name'].toString();
      }
      return null;
    } catch (e) {
      debugPrint('❌ [GEOCODING] Reverse error: $e');
      return null;
    }
  }
}

class MapSuggestion {
  final String displayName;
  final double lat;
  final double lon;

  MapSuggestion({
    required this.displayName,
    required this.lat,
    required this.lon,
  });

  factory MapSuggestion.fromJson(Map<String, dynamic> json) {
    return MapSuggestion(
      displayName: json['display_name'] ?? '',
      lat: double.tryParse(json['lat']?.toString() ?? '0') ?? 0,
      lon: double.tryParse(json['lon']?.toString() ?? '0') ?? 0,
    );
  }

  @override
  String toString() => 'MapSuggestion($displayName, $lat, $lon)';
}
