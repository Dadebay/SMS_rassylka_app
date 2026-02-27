import 'package:get_storage/get_storage.dart';

/// Manages API URLs with GetStorage persistence.
/// URLs are stored in GetStorage so they survive app restarts.
class ApiConstants {
  ApiConstants._();

  static final GetStorage _storage = GetStorage();

  // Storage keys
  static const String _baseUrlKey = 'api_base_url';
  static const String _clientsUrlKey = 'api_clients_url';

  // Default values
  static const String defaultBaseUrl = 'http://216.250.11.255:9000/api/';
  static const String defaultClientsUrl = 'http://216.250.14.110:8000/clients/';

  /// Get the current base URL (reads from GetStorage, falls back to default)
  static String get baseUrl {
    return _storage.read<String>(_baseUrlKey) ?? defaultBaseUrl;
  }

  /// Set a new base URL (persisted in GetStorage)
  static Future<void> setBaseUrl(String url) async {
    String formatted = url.trim();
    if (formatted.isNotEmpty && !formatted.endsWith('/')) {
      formatted = '$formatted/';
    }
    await _storage.write(_baseUrlKey, formatted);
  }

  /// Get the current clients URL (reads from GetStorage, falls back to default)
  static String get clientsUrl {
    return _storage.read<String>(_clientsUrlKey) ?? defaultClientsUrl;
  }

  /// Set a new clients URL (persisted in GetStorage)
  static Future<void> setClientsUrl(String url) async {
    String formatted = url.trim();
    if (formatted.isNotEmpty && !formatted.endsWith('/')) {
      formatted = '$formatted/';
    }
    await _storage.write(_clientsUrlKey, formatted);
  }

  /// Reset all URLs to defaults
  static Future<void> resetToDefaults() async {
    await _storage.remove(_baseUrlKey);
    await _storage.remove(_clientsUrlKey);
  }
}
