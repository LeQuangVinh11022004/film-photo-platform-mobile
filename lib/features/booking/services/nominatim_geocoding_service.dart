import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

class NominatimLocation {
  final LatLng coordinates;
  final String displayName;

  const NominatimLocation({
    required this.coordinates,
    required this.displayName,
  });
}

class NominatimGeocodingService {
  static const String _baseUrl = 'https://nominatim.openstreetmap.org/search';
  static const String _reverseBaseUrl =
      'https://nominatim.openstreetmap.org/reverse';
  static const String _userAgent =
      'FilmPhotographyPlatformMobile/1.0 (com.fa26se091.film_photography_platform)';

  static final Map<String, NominatimLocation?> _cache = {};

  /// Reverse geocode coordinates into city/province and country via Nominatim.
  static Future<({String cityOrProvince, String country})?> reverseGeocodeCity(
    double latitude,
    double longitude,
  ) async {
    try {
      final uri = Uri.parse(_reverseBaseUrl).replace(
        queryParameters: {
          'lat': latitude.toString(),
          'lon': longitude.toString(),
          'format': 'jsonv2',
          'addressdetails': '1',
          'zoom': '10',
          'accept-language': 'vi,en',
        },
      );

      final response = await http
          .get(
            uri,
            headers: const {
              'User-Agent': _userAgent,
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return null;

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return null;

      final address = decoded['address'];
      if (address is! Map<String, dynamic>) return null;

      // In Vietnam, Nominatim puts centrally-governed cities (HCMC, Hanoi, Da Nang, Can Tho)
      // in `city` or `state`, and provinces in `state` or `province`.
      final candidates = [
        address['state'],
        address['city'],
        address['province'],
        address['county'],
        address['town'],
      ];

      String? resolvedCity;
      for (final candidate in candidates) {
        final text = candidate?.toString().trim() ?? '';
        if (text.isNotEmpty) {
          resolvedCity = text;
          break;
        }
      }

      if (resolvedCity == null || resolvedCity.isEmpty) return null;
      final country = (address['country']?.toString().trim() ?? '').isNotEmpty
          ? address['country'].toString().trim()
          : 'Việt Nam';

      return (cityOrProvince: resolvedCity, country: country);
    } catch (e) {
      debugPrint('Nominatim reverse geocoding error: $e');
      return null;
    }
  }

  /// Geocode an address string via OpenStreetMap Nominatim.
  /// Falls back to progressively broader address segments if the full string
  /// has no exact match (common with newly renamed wards/house numbers in VN).
  static Future<NominatimLocation?> geocodeAddress(
    String rawAddress, {
    bool forceRefresh = false,
  }) async {
    final address = rawAddress.trim();
    if (address.isEmpty) return null;

    final cacheKey = address.toLowerCase();
    if (!forceRefresh && _cache.containsKey(cacheKey)) {
      return _cache[cacheKey];
    }

    final queries = _buildFallbackQueries(address);
    for (final query in queries) {
      final result = await _queryNominatim(query);
      if (result != null) {
        _cache[cacheKey] = result;
        return result;
      }
    }

    _cache[cacheKey] = null;
    return null;
  }

  static List<String> _buildFallbackQueries(String address) {
    final queries = <String>[address];
    final parts = address
        .split(',')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    if (parts.isNotEmpty) {
      // Strip leading house number (e.g. "138 Lê Văn Việt" -> "Lê Văn Việt")
      final withoutHouseNumber =
          parts.first.replaceFirst(RegExp(r'^\d+[A-Za-z0-9/\-]*\s+'), '').trim();
      if (withoutHouseNumber.isNotEmpty && withoutHouseNumber != parts.first) {
        final candidate = [withoutHouseNumber, ...parts.skip(1)].join(', ');
        if (!queries.contains(candidate)) {
          queries.add(candidate);
        }
      }

      // Drop first segment(s) if full street isn't indexed
      if (parts.length >= 3) {
        final broader = parts.skip(1).join(', ');
        if (!queries.contains(broader)) {
          queries.add(broader);
        }
      }
      if (parts.length >= 2) {
        final cityOnly = parts.last;
        if (!queries.contains(cityOnly)) {
          queries.add(cityOnly);
        }
      }
    }
    return queries;
  }

  static Future<NominatimLocation?> _queryNominatim(String query) async {
    try {
      final uri = Uri.parse(_baseUrl).replace(
        queryParameters: {
          'q': query,
          'format': 'jsonv2',
          'limit': '1',
          'accept-language': 'vi,en',
        },
      );

      final response = await http
          .get(
            uri,
            headers: const {
              'User-Agent': _userAgent,
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return null;

      final decoded = jsonDecode(response.body);
      if (decoded is! List || decoded.isEmpty) return null;

      final first = decoded.first;
      if (first is! Map<String, dynamic>) return null;

      final lat = double.tryParse(first['lat']?.toString() ?? '');
      final lon = double.tryParse(first['lon']?.toString() ?? '');
      if (lat == null || lon == null) return null;

      return NominatimLocation(
        coordinates: LatLng(lat, lon),
        displayName: first['display_name']?.toString() ?? query,
      );
    } catch (e) {
      debugPrint('Nominatim geocoding error for "$query": $e');
      return null;
    }
  }

  /// Opens the device's native maps application with the given address.
  static Future<bool> openAddressInMapsApp(String rawAddress) async {
    final address = rawAddress.trim();
    if (address.isEmpty) return false;

    final encodedQuery = Uri.encodeComponent(address);
    final List<Uri> candidates = [];

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      candidates.add(Uri.parse('geo:0,0?q=$encodedQuery'));
      candidates.add(
        Uri.parse('https://www.google.com/maps/search/?api=1&query=$encodedQuery'),
      );
    } else if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      candidates.add(Uri.parse('https://maps.apple.com/?q=$encodedQuery'));
      candidates.add(
        Uri.parse('https://www.google.com/maps/search/?api=1&query=$encodedQuery'),
      );
    } else {
      candidates.add(
        Uri.parse('https://www.google.com/maps/search/?api=1&query=$encodedQuery'),
      );
      candidates.add(
        Uri.parse('https://www.openstreetmap.org/search?query=$encodedQuery'),
      );
    }

    for (final uri in candidates) {
      try {
        final launched = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (launched) return true;
      } catch (e) {
        debugPrint('Failed to launch map URI $uri: $e');
      }
    }
    return false;
  }
}
