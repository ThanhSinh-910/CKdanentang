import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import '../dependency/injection.dart';
import 'api_service.dart';

/// Tọa độ chuẩn các chợ DNGO dùng để tính khoảng cách giao hàng.
const Map<String, ({String name, double lat, double lng})> kMarketCoordinates = {
  'C01': (name: 'Chợ Bến Thành', lat: 10.7725, lng: 106.6980),
  'DN01': (name: 'Chợ Hàn', lat: 16.0680, lng: 108.2244),
  'DN02': (name: 'Chợ Bắc Mỹ An', lat: 16.0487, lng: 108.2414),
};

/// Service gợi ý địa chỉ, reverse-geocode trên OpenStreetMap Nominatim và tính phí giao theo km.
class GeocodingService {
  static const String _baseUrl = 'https://nominatim.openstreetmap.org/search';
  static const String _reverseUrl = 'https://nominatim.openstreetmap.org/reverse';
  final ApiService? _apiService;

  GeocodingService({ApiService? apiService})
      : _apiService = apiService ??
            (isDependencyRegistered<ApiService>() ? getIt<ApiService>() : null);

  Dio get _dio => _apiService?.dio ?? Dio();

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

  /// Search for address suggestions based on a query string
  Future<List<MapSuggestion>> searchAddress(String query) async {
    if (query.length < 3) return [];

    try {
      final response = await _dio.get(
        _baseUrl,
        queryParameters: {
          'q': query,
          'format': 'json',
          'limit': 5,
          'addressdetails': 1,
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

      final List<dynamic> data = response.data as List<dynamic>;
      return data
          .map((item) => MapSuggestion.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('❌ [GEOCODING] Error: $e');
      return [];
    }
  }

  /// Reverse-geocode từ tọa độ bản đồ sang địa chỉ tiếng Việt.
  Future<String?> reverseGeocode(double lat, double lng) async {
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
