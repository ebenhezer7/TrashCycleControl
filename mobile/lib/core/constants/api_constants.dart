/// Konfigurasi URL dan Timeout REST API Backend Laravel
class ApiConstants {
  static const String baseUrl = 'http://10.158.202.8:8000/api';
  static const String tokenKey = 'auth_token';
  static const Duration timeoutDuration = Duration(seconds: 10);
}
