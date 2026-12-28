import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/project.dart';

typedef JsonMap = Map<String, dynamic>;
typedef JsonList = List;

class ApiService {
  static String _serverUrl = '';
  static String _apiKey = '1111';
  static String _technicien = '';
  static String _userToken = '';
  static String _username = '';
  static String _fullName = '';
  static String _role = '';
  static int _userId = 0;

  static String get serverUrl => _serverUrl;
  static String get apiKey => _apiKey;
  static String get technicien => _fullName.isNotEmpty ? _fullName : _technicien;
  static String get userToken => _userToken;
  static String get username => _username;
  static String get fullName => _fullName;
  static String get role => _role;
  static int get userId => _userId;
  static bool get isAdmin => _role == 'admin';
  static bool get isLoggedIn => _userToken.isNotEmpty;
  static bool get isConfigured => _serverUrl.isNotEmpty;

  static String cleanUrl(String url) {
    url = url.trim().replaceAll("'", '').replaceAll('"', '');
    if (url.isNotEmpty && !url.startsWith('http')) {
      url = 'https://$url';
    }
    return url.replaceAll(RegExp(r'/$'), '');
  }

  static Future<void> loadConfig() async {
    final prefs = await SharedPreferences.getInstance();
    _serverUrl = prefs.getString('server_url') ?? '';
    _apiKey = prefs.getString('api_key') ?? '1111';
    _technicien = prefs.getString('technicien') ?? '';
    _userToken = prefs.getString('user_token') ?? '';
    _username = prefs.getString('user_username') ?? '';
    _fullName = prefs.getString('user_full_name') ?? '';
    _role = prefs.getString('user_role') ?? '';
    _userId = prefs.getInt('user_id') ?? 0;
  }

  static Future<void> saveConfig(String url, String key, String tech) async {
    url = cleanUrl(url);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('server_url', url);
    await prefs.setString('api_key', key.trim());
    await prefs.setString('technicien', tech.trim());
    _serverUrl = url;
    _apiKey = key.trim();
    _technicien = tech.trim();
  }

  static Map<String, String> authHeaders({bool jsonContent = true}) {
    final headers = <String, String>{
      'X-API-Key': _apiKey,
    };
    if (jsonContent) {
      headers['Content-Type'] = 'application/json';
    }
    if (_userToken.isNotEmpty) {
      headers['X-User-Token'] = _userToken;
    }
    return headers;
  }

  static Map<String, String> get _headers => authHeaders(jsonContent: true);

  static Future<JsonMap> login({
    required String url,
    required String apiKey,
    required String username,
    required String password,
  }) async {
    final cleaned = cleanUrl(url);
    final key = apiKey.trim();
    if (cleaned.isEmpty || username.trim().isEmpty || password.isEmpty) {
      return {'success': false, 'message': 'Veuillez remplir tous les champs'};
    }

    try {
      final res = await http
          .post(
        Uri.parse('$cleaned/auth.php'),
        headers: {
          'Content-Type': 'application/json',
          'X-API-Key': key,
        },
        body: jsonEncode({
          'action': 'login',
          'username': username.trim(),
          'password': password,
        }),
      )
          .timeout(const Duration(seconds: 15));

      if (res.body.trim().isEmpty) {
        return {
          'success': false,
          'message': 'Réponse vide du serveur (HTTP ${res.statusCode}).',
        };
      }

      dynamic decoded;
      try {
        decoded = jsonDecode(res.body);
      } catch (_) {
        return {
          'success': false,
          'message':
          'Réponse invalide (HTTP ${res.statusCode}): ${res.body.substring(0, res.body.length.clamp(0, 120))}',
        };
      }

    if (res.statusCode == 200 &&
          decoded is Map &&
          decoded['success'] == true &&
          decoded['user'] != null) {
        final u = JsonMap.from(decoded['user']);
        final token = (decoded['token'] ?? u['token'] ?? '').toString().trim();
        if (token.isEmpty) {
          return {
            'success': false,
            'message': 'Jeton de session manquant (token).',
          };
        }
        final prefs = await SharedPreferences.getInstance();
        _serverUrl = cleaned;
        _apiKey = key;
        _userToken = token;
        _username = (u['username'] ?? '').toString();
        _fullName = (u['nom'] ?? u['full_name'] ?? '').toString();
        _role = (u['role'] ?? 'technicien').toString();
        _userId = int.tryParse((u['id'] ?? '0').toString()) ?? 0;
        _technicien = _fullName.isNotEmpty ? _fullName : _username;

        await prefs.setString('server_url', _serverUrl);
        await prefs.setString('api_key', _apiKey);
        await prefs.setString('user_token', _userToken);
        await prefs.setString('user_username', _username);
        await prefs.setString('user_full_name', _fullName);
        await prefs.setString('user_role', _role);
        await prefs.setInt('user_id', _userId);
        await prefs.setString('technicien', _technicien);

        return {'success': true, 'user': u, 'token': token};
      }
      return {
        'success': false,
        'message': (decoded is Map ? decoded['message'] : null) ??
            'Identifiants incorrects (${res.statusCode})',
      };
    } catch (e) {
      return {'success': false, 'message': 'Erreur de connexion: $e'};
    }
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_token');
    await prefs.remove('user_username');
    await prefs.remove('user_full_name');
    await prefs.remove('user_role');
    await prefs.remove('user_id');
    _userToken = '';
    _username = '';
    _fullName = '';
    _role = '';
    _userId = 0;
  }

  static Future<JsonList?> fetchUsers() async {
    if (!isConfigured || !isLoggedIn) return null;
    try {
      final res = await http
          .get(
        Uri.parse('$_serverUrl/users.php'),
        headers: authHeaders(jsonContent: false),
      )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map && decoded['success'] == true) {
          final raw = (decoded['data'] as List?) ?? [];
          return raw.map((e) => JsonMap.from(e as Map)).toList();
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<JsonMap> saveUser({
    int? id,
    required String username,
    required String fullName,
    String password = '',
    String role = 'technicien',
    String phone = '',
    int active = 1,
  }) async {
    if (!isConfigured || !isLoggedIn) {
      return {'success': false, 'message': 'Non connecté'};
    }
    try {
      final payload = <String, dynamic>{
        if (id != null && id > 0) 'id': id,
        'username': username.trim(),
        'nom': fullName.trim(),
        'full_name': fullName.trim(),
        'password': password,
        'role': role,
        'phone': phone.trim(),
        'actif': active,
        'active': active,
      };
      final res = await http
          .post(
        Uri.parse('$_serverUrl/users.php'),
        headers: authHeaders(jsonContent: true),
        body: jsonEncode(payload),
      )
          .timeout(const Duration(seconds: 15));
      final decoded = jsonDecode(res.body);
      if (decoded is Map) {
        return JsonMap.from(decoded);
      }
      return {'success': false, 'message': 'Erreur serveur'};
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  static Future<JsonMap> deleteUser(int id) async {
    if (!isConfigured || !isLoggedIn) {
      return {'success': false, 'message': 'Non connecté'};
    }
    try {
      final res = await http
          .delete(
        Uri.parse('$_serverUrl/users.php?id=$id'),
        headers: authHeaders(jsonContent: false),
      )
          .timeout(const Duration(seconds: 15));
      final decoded = jsonDecode(res.body);
      if (decoded is Map) {
        return JsonMap.from(decoded);
      }
      return {'success': false, 'message': 'Erreur serveur'};
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  static Future<bool> syncProject(Project project) async {
    if (!isConfigured) return false;
    try {
      final body = project.toJson();
      body['technicien'] = project.technicien.isNotEmpty
          ? project.technicien
          : technicien;
      final res = await http
          .post(
        Uri.parse('$_serverUrl/projects.php'),
        headers: _headers,
        body: jsonEncode(body),
      )
          .timeout(const Duration(seconds: 30));
      return _isOkResponse(res);
    } catch (_) {
      return false;
    }
  }

  static bool _isOkResponse(http.Response res) {
    if (res.statusCode != 200 && res.statusCode != 201) return false;
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map && decoded.containsKey('success')) {
        return decoded['success'] == true;
      }
    } catch (_) {}
    return true;
  }

  static Future<JsonList?> fetchProjects() async {
    if (!isConfigured) return null;
    try {
      final res = await http
          .get(
        Uri.parse('$_serverUrl/projects.php'),
        headers: authHeaders(jsonContent: false),
      )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        if (json['success'] == true) {
          final raw = (json['data'] as List?) ?? [];
          return raw.map((e) => JsonMap.from(e as Map)).toList();
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> deleteProject(String id) async {
    if (!isConfigured) return false;
    try {
      final res = await http
          .delete(
        Uri.parse('$_serverUrl/projects.php?id=$id'),
        headers: authHeaders(jsonContent: false),
      )
          .timeout(const Duration(seconds: 15));
      return _isOkResponse(res);
    } catch (_) {
      return false;
    }
  }

  static Future<bool> testConnection() async {
    if (!isConfigured) return false;
    try {
      final res = await http
          .get(
        Uri.parse('$_serverUrl/projects.php'),
        headers: authHeaders(jsonContent: false),
      )
          .timeout(const Duration(seconds: 10));
      return res.statusCode == 200 || res.statusCode == 401;
    } catch (_) {
      return false;
    }
  }
}