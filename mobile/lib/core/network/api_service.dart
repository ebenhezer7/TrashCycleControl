import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/dashboard/data/models/device_model.dart';
import '../constants/api_constants.dart';
import '../services/log_service.dart';

/// Service HTTP Client Terpusat untuk REST API Laravel Backend.
class ApiService {
  static const String baseUrl = ApiConstants.baseUrl;
  static const String tokenKey = ApiConstants.tokenKey;
  static const Duration timeoutDuration = ApiConstants.timeoutDuration;

  final http.Client _client;

  ApiService({http.Client? client}) : _client = client ?? http.Client();

  Future<Map<String, String>> _getHeaders() async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };

    final token = await getToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    return headers;
  }

  /// 1. Autentikasi (Login) Petugas Lapangan.
  Future<Map<String, dynamic>> login(String email, String password) async {
    final Uri url = Uri.parse('$baseUrl/auth/login');

    try {
      final Map<String, dynamic> payload = {
        'email': email,
        'password': password,
      };

      Log.info('Mengirim request login ke $url');

      final response = await _client
          .post(
            url,
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: json.encode(payload),
          )
          .timeout(timeoutDuration);

      final dynamic decodedBody = json.decode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        String? token;
        Map<String, dynamic>? userObj;
        if (decodedBody is Map<String, dynamic>) {
          token = decodedBody['token'] as String? ??
              decodedBody['access_token'] as String? ??
              decodedBody['data']?['token'] as String?;
          userObj = decodedBody['user'] as Map<String, dynamic>? ??
              decodedBody['data']?['user'] as Map<String, dynamic>?;
        }

        if (token != null && token.isNotEmpty) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(tokenKey, token);

          if (userObj != null) {
            if (userObj.containsKey('id')) await prefs.setString('user_id', userObj['id'].toString());
            if (userObj.containsKey('name')) await prefs.setString('user_name', userObj['name'].toString());
            if (userObj.containsKey('email')) await prefs.setString('user_email', userObj['email'].toString());
            if (userObj.containsKey('role')) await prefs.setString('user_role', userObj['role'].toString());
          }

          Log.info('Login berhasil. Token & Session User (${userObj?['role']}) tersimpan.');
          return {
            'success': true,
            'message': 'Login berhasil',
            'token': token,
            'role': userObj?['role'] ?? 'teknisi',
          };
        } else {
          Log.warning('Response 200/201 tanpa token.');
          return {
            'success': false,
            'message': 'Login berhasil namun token tidak ditemukan.',
          };
        }
      } else {
        String errorMessage = 'Login gagal. Silakan periksa email dan password.';
        if (decodedBody is Map<String, dynamic> && decodedBody.containsKey('message')) {
          errorMessage = decodedBody['message'].toString();
        }

        Log.warning('Login gagal. Status: ${response.statusCode}, Msg: $errorMessage');
        return {
          'success': false,
          'message': errorMessage,
        };
      }
    } on SocketException catch (e, stackTrace) {
      Log.error('Koneksi terputus saat login', e, stackTrace);
      throw Exception('Koneksi terputus. Periksa jaringan internet Anda.');
    } on TimeoutException catch (e, stackTrace) {
      Log.error('Timeout saat login', e, stackTrace);
      throw Exception('Koneksi terputus. Periksa jaringan internet Anda.');
    } catch (e, stackTrace) {
      Log.error('Exception tidak terduga saat login', e, stackTrace);
      return {
        'success': false,
        'message': 'Terjadi kesalahan tidak terduga saat login: $e',
      };
    }
  }

  Future<bool> isLoggedIn() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(tokenKey);
  }

  Future<bool> logout() async {
    final prefs = await SharedPreferences.getInstance();
    Log.info('User logout. Token dihapus.');
    return await prefs.remove(tokenKey);
  }

  /// 2. Mengambil daftar alat daur ulang beserta status sensor dan alert terbarunya.
  Future<List<DeviceModel>> fetchDevices() async {
    final Uri url = Uri.parse('$baseUrl/devices');

    try {
      Log.info('Fetching devices telemetry from $url');

      final headers = await _getHeaders();
      final response = await _client.get(url, headers: headers).timeout(timeoutDuration);

      if (response.statusCode == 401) {
        Log.warning('HTTP 401 Unauthorized pada fetchDevices.');
        await logout();
        throw Exception('Sesi habis. Silakan login kembali.');
      }

      if (response.statusCode == 200) {
        final dynamic decodedData = json.decode(response.body);

        List<dynamic> jsonList;
        if (decodedData is List) {
          jsonList = decodedData;
        } else if (decodedData is Map<String, dynamic> && decodedData.containsKey('data')) {
          jsonList = decodedData['data'] as List<dynamic>;
        } else {
          jsonList = [];
        }

        final devices = jsonList
            .map((item) => DeviceModel.fromJson(item as Map<String, dynamic>))
            .toList();

        Log.info('Berhasil memuat ${devices.length} devices.');
        return devices;
      } else {
        Log.error('Server error HTTP ${response.statusCode} saat fetchDevices.');
        throw HttpException('Server merespons dengan status code ${response.statusCode}');
      }
    } on SocketException catch (e, stackTrace) {
      Log.error('Koneksi terputus saat fetchDevices (SocketException)', e, stackTrace);
      throw Exception('Koneksi terputus. Periksa jaringan internet Anda.');
    } on TimeoutException catch (e, stackTrace) {
      Log.error('Timeout saat fetchDevices (TimeoutException)', e, stackTrace);
      throw Exception('Koneksi terputus. Periksa jaringan internet Anda.');
    } on FormatException catch (e, stackTrace) {
      Log.error('JSON malformed saat fetchDevices (FormatException)', e, stackTrace);
      throw FormatException('Format data dari server tidak valid: ${e.message}');
    } catch (e, stackTrace) {
      Log.error('Unhandled exception saat fetchDevices', e, stackTrace);
      rethrow;
    }
  }

  /// 3. Mengirimkan log tindakan perbaikan saat petugas lapangan menekan tombol "Tandai Selesai".
  Future<bool> resolveAction(String deviceId, String actionText) async {
    final Uri url = Uri.parse('$baseUrl/actions');

    try {
      final Map<String, dynamic> payload = {
        'device_id': deviceId,
        'action_text': actionText,
        'timestamp': DateTime.now().toIso8601String(),
      };

      Log.info('Sending resolve action to $url for device $deviceId');

      final headers = await _getHeaders();
      final response = await _client
          .post(
            url,
            headers: headers,
            body: json.encode(payload),
          )
          .timeout(timeoutDuration);

      if (response.statusCode == 401) {
        Log.warning('HTTP 401 Unauthorized pada resolveAction.');
        await logout();
        throw Exception('Sesi habis. Silakan login kembali.');
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        Log.info('Resolve action berhasil dikirim untuk device $deviceId');
        return true;
      } else {
        Log.warning('Gagal resolve action. Status: ${response.statusCode}');
        return false;
      }
    } on SocketException catch (e, stackTrace) {
      Log.error('Koneksi terputus saat resolveAction', e, stackTrace);
      throw Exception('Koneksi terputus. Periksa jaringan internet Anda.');
    } on TimeoutException catch (e, stackTrace) {
      Log.error('Timeout saat resolveAction', e, stackTrace);
      throw Exception('Koneksi terputus. Periksa jaringan internet Anda.');
    } catch (e, stackTrace) {
      Log.error('Unhandled exception saat resolveAction', e, stackTrace);
      rethrow;
    }
  }

  Future<bool> resolveDeviceIssue(String deviceId, [String? actionText]) async {
    final text = actionText ?? 'Pemulihan status alat ke Normal oleh petugas.';
    return resolveAction(deviceId, text);
  }

  Future<bool> postActionLog(String deviceId, String action) async {
    return resolveAction(deviceId, action);
  }

  /// 4. Absen Masuk (Clock-In) dengan deskripsi kegiatan
  Future<Map<String, dynamic>> clockIn(String clockInActivity) async {
    final Uri url = Uri.parse('$baseUrl/attendances/clock-in');

    try {
      final headers = await _getHeaders();
      final response = await _client
          .post(
            url,
            headers: headers,
            body: json.encode({'clock_in_activity': clockInActivity}),
          )
          .timeout(timeoutDuration);

      final decoded = json.decode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': true, 'message': decoded['message'] ?? 'Absen masuk berhasil.'};
      } else {
        String msg = 'Gagal melakukan absen masuk.';
        if (decoded is Map<String, dynamic>) {
          if (decoded['message'] != null) msg = decoded['message'].toString();
          if (decoded['errors']?['clock_in_activity'] != null) {
            msg = (decoded['errors']['clock_in_activity'] as List).first.toString();
          } else if (decoded['errors']?['attendance'] != null) {
            msg = (decoded['errors']['attendance'] as List).first.toString();
          }
        }
        return {'success': false, 'message': msg};
      }
    } catch (e) {
      return {'success': false, 'message': 'Terjadi kesalahan: $e'};
    }
  }

  /// 5. Absen Pulang (Clock-Out) dengan laporan kegiatan
  Future<Map<String, dynamic>> clockOut({
    required String clockOutActivity,
    required bool hasIssue,
    String? issueSolution,
    required String tomorrowPlan,
  }) async {
    final Uri url = Uri.parse('$baseUrl/attendances/clock-out');

    try {
      final headers = await _getHeaders();
      final payload = {
        'clock_out_activity': clockOutActivity,
        'has_issue': hasIssue,
        'issue_solution': issueSolution ?? '',
        'tomorrow_plan': tomorrowPlan,
      };

      final response = await _client
          .post(
            url,
            headers: headers,
            body: json.encode(payload),
          )
          .timeout(timeoutDuration);

      final decoded = json.decode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': true, 'message': decoded['message'] ?? 'Absen pulang berhasil.'};
      } else {
        String msg = 'Gagal melakukan absen pulang.';
        if (decoded is Map<String, dynamic>) {
          if (decoded['message'] != null) msg = decoded['message'].toString();
          if (decoded['errors']?['attendance'] != null) {
            msg = (decoded['errors']['attendance'] as List).first.toString();
          } else if (decoded['errors']?['clock_out_activity'] != null) {
            msg = (decoded['errors']['clock_out_activity'] as List).first.toString();
          } else if (decoded['errors']?['tomorrow_plan'] != null) {
            msg = (decoded['errors']['tomorrow_plan'] as List).first.toString();
          } else if (decoded['errors']?['issue_solution'] != null) {
            msg = (decoded['errors']['issue_solution'] as List).first.toString();
          }
        }
        return {'success': false, 'message': msg};
      }
    } catch (e) {
      return {'success': false, 'message': 'Terjadi kesalahan: $e'};
    }
  }

  /// 6. Mengambil daftar/riwayat absensi sesuai role RBAC
  Future<List<Map<String, dynamic>>> fetchAttendances() async {
    final Uri url = Uri.parse('$baseUrl/attendances');

    try {
      final headers = await _getHeaders();
      final response = await _client.get(url, headers: headers).timeout(timeoutDuration);

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic> && decoded.containsKey('data')) {
          return List<Map<String, dynamic>>.from(decoded['data']);
        }
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  /// 7. Mengambil daftar user (Khusus Admin)
  Future<List<Map<String, dynamic>>> fetchUsers() async {
    final Uri url = Uri.parse('$baseUrl/users');

    try {
      final headers = await _getHeaders();
      final response = await _client.get(url, headers: headers).timeout(timeoutDuration);

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic> && decoded.containsKey('data')) {
          return List<Map<String, dynamic>>.from(decoded['data']);
        }
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  /// 8. Menambah user baru (Khusus Admin)
  Future<Map<String, dynamic>> createUser(String name, String email, String password, String role) async {
    final Uri url = Uri.parse('$baseUrl/users');

    try {
      final headers = await _getHeaders();
      final payload = {
        'name': name,
        'email': email,
        'password': password,
        'role': role,
      };

      final response = await _client.post(url, headers: headers, body: json.encode(payload)).timeout(timeoutDuration);
      final decoded = json.decode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': true, 'message': decoded['message'] ?? 'User baru berhasil dibuat.'};
      } else {
        String msg = 'Gagal membuat user.';
        if (decoded is Map<String, dynamic> && decoded['message'] != null) {
          msg = decoded['message'].toString();
        }
        return {'success': false, 'message': msg};
      }
    } catch (e) {
      return {'success': false, 'message': 'Terjadi kesalahan: $e'};
    }
  }
}
