import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Lớp Generic API Client xử lý mọi request cho ứng dụng
class ApiClient {
  // Singleton pattern để dùng chung 1 instance trên toàn app
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;

  http.Client? _client;

  ApiClient._internal() {
    _initClient();
  }

  void _initClient() {
    _client = http.Client();
  }

  /// Lấy instance http.Client (đảm bảo luôn được khởi tạo)
  http.Client get client {
    if (_client == null) {
      _initClient();
    }
    return _client!;
  }

  @visibleForTesting
  set client(http.Client? customClient) {
    _client = customClient;
  }

  /// Địa chỉ Base URL (Đã Deploy lên Azure)
  static String get defaultBaseUrl {
    return 'https://filmbooking-api-h7bghwcydwb8eecn.japaneast-01.azurewebsites.net'; 
  }

  String baseUrl = defaultBaseUrl;
  
  // Lưu trữ Token để tự động gắn vào Header của mọi Request cần xác thực
  String? _authToken;

  /// Callback được gọi khi phiên đăng nhập hết hạn (HTTP 401 khi đang có token).
  VoidCallback? onUnauthorized;

  /// Lấy Token hiện tại
  String? get authToken => _authToken;

  /// Cập nhật Token (sau khi login hoặc refresh)
  void setToken(String? token) {
    _authToken = token;
  }

  /// Xóa Token (khi đăng xuất)
  void clearToken() {
    _authToken = null;
  }

  /// Giải mã JSON an toàn sang Map (tránh crash khi server trả body rỗng hoặc HTML 500/502).
  static Map<String, dynamic>? tryDecodeMap(http.Response response) {
    try {
      final raw = utf8.decode(response.bodyBytes, allowMalformed: true).trim();
      if (raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  /// Trích xuất thông báo lỗi thân thiện từ JSON / ASP.NET ValidationProblemDetails.
  static String extractErrorMessage(
    http.Response response, {
    required String fallback,
  }) {
    final json = tryDecodeMap(response);
    if (json == null) return fallback;

    for (final key in const ['message', 'detail']) {
      final v = json[key]?.toString().trim();
      if (v != null && v.isNotEmpty) return v;
    }

    final errors = json['errors'];
    if (errors is Map) {
      for (final value in errors.values) {
        if (value is List && value.isNotEmpty) {
          final first = value.first?.toString().trim();
          if (first != null && first.isNotEmpty) return first;
        } else if (value is String && value.trim().isNotEmpty) {
          return value.trim();
        }
      }
    }

    final title = json['title']?.toString().trim();
    if (title != null && title.isNotEmpty) return title;
    return fallback;
  }

  void _checkUnauthorized(String endpoint, http.Response response) {
    if (response.statusCode == 401 &&
        _authToken != null &&
        _authToken!.isNotEmpty &&
        !endpoint.startsWith('/api/auth/')) {
      onUnauthorized?.call();
    }
  }

  /// Khởi tạo headers mặc định (tự động thêm Token nếu có)
  Map<String, String> get _headers {
    final headers = {'Content-Type': 'application/json'};
    if (_authToken != null && _authToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_authToken';
    }
    return headers;
  }

  /// Generic GET Request
  Future<http.Response> get(String endpoint) async {
    final url = Uri.parse('$baseUrl$endpoint');
    if (kDebugMode) print('GET: $url');
    final hadToken = _authToken != null && _authToken!.isNotEmpty;
    final res = await client
        .get(url, headers: _headers)
        .timeout(const Duration(seconds: 15));
    if (hadToken) _checkUnauthorized(endpoint, res);
    return res;
  }

  /// Generic POST Request
  Future<http.Response> post(
    String endpoint, {
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final url = Uri.parse('$baseUrl$endpoint');
    if (kDebugMode) print('POST: $url');
    final hadToken = _authToken != null && _authToken!.isNotEmpty;
    final res = await client
        .post(
          url,
          headers: _headers,
          body: body != null ? jsonEncode(body) : null,
        )
        .timeout(timeout);
    if (hadToken) _checkUnauthorized(endpoint, res);
    return res;
  }

  /// Generic PUT Request
  Future<http.Response> put(String endpoint, {Map<String, dynamic>? body}) async {
    final url = Uri.parse('$baseUrl$endpoint');
    if (kDebugMode) print('PUT: $url');
    final hadToken = _authToken != null && _authToken!.isNotEmpty;
    final res = await client
        .put(
          url,
          headers: _headers,
          body: body != null ? jsonEncode(body) : null,
        )
        .timeout(const Duration(seconds: 15));
    if (hadToken) _checkUnauthorized(endpoint, res);
    return res;
  }

  /// Generic PATCH Request
  Future<http.Response> patch(String endpoint, {Map<String, dynamic>? body}) async {
    final url = Uri.parse('$baseUrl$endpoint');
    if (kDebugMode) print('PATCH: $url');
    final hadToken = _authToken != null && _authToken!.isNotEmpty;
    final res = await client
        .patch(
          url,
          headers: _headers,
          body: body != null ? jsonEncode(body) : null,
        )
        .timeout(const Duration(seconds: 15));
    if (hadToken) _checkUnauthorized(endpoint, res);
    return res;
  }

  /// Generic DELETE Request
  Future<http.Response> delete(String endpoint) async {
    final url = Uri.parse('$baseUrl$endpoint');
    if (kDebugMode) print('DELETE: $url');
    final hadToken = _authToken != null && _authToken!.isNotEmpty;
    final res = await client
        .delete(url, headers: _headers)
        .timeout(const Duration(seconds: 15));
    if (hadToken) _checkUnauthorized(endpoint, res);
    return res;
  }
}
