import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

class KariyerApi {
  KariyerApi._();

  static const _configuredBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const _tokenKey = 'buildlab_access_token';
  static const _storage = FlutterSecureStorage();
  static final _client = http.Client();

  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await _request(
      'POST',
      '/api/auth/login',
      body: {'email': email, 'password': password},
    );
    return _saveSession(response);
  }

  static Future<Map<String, dynamic>> startGithubLogin() async {
    return _asMap(await _request('POST', '/api/auth/github/device'));
  }

  static Future<Map<String, dynamic>> pollGithubLogin({
    required String username,
    required String deviceCode,
  }) async {
    final response = _asMap(
      await _request(
        'POST',
        '/api/auth/github',
        body: {'username': username, 'deviceCode': deviceCode},
      ),
    );
    if (response['pending'] == true) return response;
    return _saveSession(response);
  }

  static Future<Map<String, dynamic>> loginWithGoogle({
    required String idToken,
  }) async {
    final response = await _request(
      'POST',
      '/api/auth/google',
      body: {'idToken': idToken},
    );
    return _saveSession(response);
  }

  static Future<Map<String, dynamic>> register({
    required String fullName,
    required String username,
    required String email,
    required String password,
  }) async {
    final response = await _request(
      'POST',
      '/api/auth/register',
      body: {
        'fullName': fullName,
        'username': username,
        'email': email,
        'password': password,
      },
    );
    return _saveSession(response);
  }

  static Future<Map<String, dynamic>> currentUser() async {
    return _asMap(await _request('GET', '/api/users/me', authenticated: true));
  }

  static Future<Map<String, dynamic>> settings() async {
    return _asMap(await _request('GET', '/api/settings', authenticated: true));
  }

  static Future<Map<String, dynamic>> updateAppearance(
    Map<String, dynamic> appearance,
  ) async {
    return _asMap(
      await _request(
        'PATCH',
        '/api/settings/appearance',
        authenticated: true,
        body: appearance,
      ),
    );
  }

  static Future<Map<String, dynamic>> updatePreferences(
    Map<String, dynamic> preferences,
  ) async {
    return _asMap(
      await _request(
        'PATCH',
        '/api/settings/preferences',
        authenticated: true,
        body: preferences,
      ),
    );
  }

  static Future<Map<String, dynamic>> updateProfile(
    Map<String, dynamic> profile,
  ) async {
    return _asMap(
      await _request(
        'PUT',
        '/api/users/profile',
        authenticated: true,
        body: profile,
      ),
    );
  }

  static Future<Map<String, dynamic>> uploadAvatar({
    String? path,
    Uint8List? bytes,
    required String fileName,
    String mimeType = 'image/jpeg',
  }) async {
    final token = await _readToken();
    if (token == null) {
      throw const KariyerApiException('Devam etmek için önce giriş yapın.');
    }

    late final http.Response response;
    try {
      if (bytes == null && (path == null || path.isEmpty)) {
        throw const KariyerApiException('Profil fotoğrafı okunamadı.');
      }
      final avatarFile = bytes != null
          ? http.MultipartFile.fromBytes(
              'avatar',
              bytes,
              filename: fileName,
              contentType: MediaType.parse(mimeType),
            )
          : await http.MultipartFile.fromPath(
              'avatar',
              path!,
              filename: fileName,
            );
      final request =
          http.MultipartRequest('POST', _endpoint('/api/users/me/avatar'))
            ..headers['Authorization'] = 'Bearer $token'
            ..files.add(avatarFile);
      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 30));
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const KariyerApiException(
        'Fotoğraf yüklemesi zaman aşımına uğradı.',
      );
    } on http.ClientException {
      throw const KariyerApiException('Fotoğraf sunucuya yüklenemedi.');
    }

    dynamic decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        throw const KariyerApiException('Sunucu geçersiz bir yanıt döndürdü.');
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw KariyerApiException(
        decoded is Map<String, dynamic>
            ? decoded['message']?.toString() ?? 'Fotoğraf yüklenemedi.'
            : 'Fotoğraf yüklenemedi.',
      );
    }
    return _asMap(decoded);
  }

  static String mediaUrl(String value) {
    final uri = Uri.tryParse(value);
    if (uri != null && uri.hasScheme) return value;
    return _endpoint(value).toString();
  }

  static Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _request(
      'PUT',
      '/api/settings/password',
      authenticated: true,
      body: {'currentPassword': currentPassword, 'newPassword': newPassword},
    );
  }

  static Future<void> deleteAccount({String password = ''}) async {
    await _request(
      'DELETE',
      '/api/settings/account',
      authenticated: true,
      body: {'password': password},
    );
    await logout();
  }

  static Future<List<Map<String, dynamic>>> blockedUsers() async {
    return _asList(
      await _request('GET', '/api/users/me/blocked', authenticated: true),
    );
  }

  static Future<Map<String, dynamic>> blockUser(
    String userId, {
    required bool blocked,
  }) async {
    return _asMap(
      await _request(
        'POST',
        '/api/users/${Uri.encodeComponent(userId)}/block',
        authenticated: true,
        body: {'blocked': blocked},
      ),
    );
  }

  static Future<Map<String, List<Map<String, dynamic>>>> mySocial() async {
    final response = _asMap(
      await _request('GET', '/api/users/me/social', authenticated: true),
    );
    return {
      'followers': _asList(response['followers']),
      'following': _asList(response['following']),
    };
  }

  static Future<Map<String, dynamic>> user(String userId) async {
    return _asMap(
      await _request(
        'GET',
        '/api/users/${Uri.encodeComponent(userId)}',
        authenticated: true,
      ),
    );
  }

  static Future<Map<String, dynamic>> follow(
    String userId, {
    required bool followed,
  }) async {
    return _asMap(
      await _request(
        'POST',
        '/api/users/${Uri.encodeComponent(userId)}/follow',
        authenticated: true,
        body: {'followed': followed},
      ),
    );
  }

  static Future<List<Map<String, dynamic>>> posts() async {
    return _asList(await _request('GET', '/api/posts', authenticated: true));
  }

  static Future<List<Map<String, dynamic>>> users({String? search}) async {
    final query = search == null || search.trim().isEmpty
        ? ''
        : '?search=${Uri.encodeQueryComponent(search.trim())}';
    return _asList(
      await _request('GET', '/api/users$query', authenticated: true),
    );
  }

  static Future<Map<String, dynamic>> post(String postId) async {
    return _asMap(
      await _request(
        'GET',
        '/api/posts/${Uri.encodeComponent(postId)}',
        authenticated: true,
      ),
    );
  }

  static Future<Map<String, dynamic>> createPost({
    required String content,
    String visibility = 'public',
    List<String> tags = const [],
    List<Map<String, dynamic>> attachments = const [],
  }) async {
    return _asMap(
      await _request(
        'POST',
        '/api/posts',
        authenticated: true,
        body: {
          'content': content,
          'visibility': visibility,
          'tags': tags,
          'attachments': attachments,
        },
      ),
    );
  }

  static Future<Map<String, dynamic>> setPostLiked(
    String postId, {
    required bool liked,
  }) async {
    return _asMap(
      await _request(
        'POST',
        '/api/posts/${Uri.encodeComponent(postId)}/like',
        authenticated: true,
        body: {'liked': liked},
      ),
    );
  }

  static Future<Map<String, dynamic>> addPostComment(
    String postId, {
    required String text,
  }) async {
    return _asMap(
      await _request(
        'POST',
        '/api/posts/${Uri.encodeComponent(postId)}/comments',
        authenticated: true,
        body: {'text': text},
      ),
    );
  }

  static Future<void> deletePostComment(String postId, String commentId) async {
    await _request(
      'DELETE',
      '/api/posts/${Uri.encodeComponent(postId)}/comments/${Uri.encodeComponent(commentId)}',
      authenticated: true,
    );
  }

  static Future<List<Map<String, dynamic>>> projects({String? search}) async {
    final query = search == null || search.trim().isEmpty
        ? ''
        : '?search=${Uri.encodeQueryComponent(search.trim())}';
    return _asList(
      await _request('GET', '/api/projects$query', authenticated: true),
    );
  }

  static Future<Map<String, dynamic>> project(String projectId) async {
    return _asMap(
      await _request(
        'GET',
        '/api/projects/${Uri.encodeComponent(projectId)}',
        authenticated: true,
      ),
    );
  }

  static Future<Map<String, dynamic>> setProjectLiked(
    String projectId, {
    required bool liked,
  }) async {
    return _asMap(
      await _request(
        'POST',
        '/api/projects/${Uri.encodeComponent(projectId)}/like',
        authenticated: true,
        body: {'liked': liked},
      ),
    );
  }

  static Future<Map<String, dynamic>> addProjectComment(
    String projectId, {
    required String text,
  }) async {
    return _asMap(
      await _request(
        'POST',
        '/api/projects/${Uri.encodeComponent(projectId)}/comments',
        authenticated: true,
        body: {'text': text},
      ),
    );
  }

  static Future<void> deleteProjectComment(
    String projectId,
    String commentId,
  ) async {
    await _request(
      'DELETE',
      '/api/projects/${Uri.encodeComponent(projectId)}/comments/${Uri.encodeComponent(commentId)}',
      authenticated: true,
    );
  }

  static Future<Map<String, dynamic>> createProject({
    required String title,
    required String description,
    required String repoUrl,
    List<String> techStack = const [],
    List<Map<String, dynamic>> attachments = const [],
  }) async {
    return _asMap(
      await _request(
        'POST',
        '/api/projects',
        authenticated: true,
        body: {
          'title': title,
          'description': description,
          'repoUrl': repoUrl,
          'techStack': techStack,
          'attachments': attachments,
        },
      ),
    );
  }

  static Future<List<Map<String, dynamic>>> messages() async {
    return _asList(await _request('GET', '/api/messages', authenticated: true));
  }

  static Future<List<Map<String, dynamic>>> conversation(String userId) async {
    return _asList(
      await _request(
        'GET',
        '/api/messages/${Uri.encodeComponent(userId)}',
        authenticated: true,
      ),
    );
  }

  static Future<Map<String, dynamic>> sendMessage(
    String userId, {
    required String content,
  }) async {
    return _asMap(
      await _request(
        'POST',
        '/api/messages/${Uri.encodeComponent(userId)}',
        authenticated: true,
        body: {'content': content},
      ),
    );
  }

  static Future<void> deleteMessage(String messageId) async {
    await _request(
      'DELETE',
      '/api/messages/${Uri.encodeComponent(messageId)}',
      authenticated: true,
    );
  }

  static Future<List<Map<String, dynamic>>> notifications() async {
    return _asList(
      await _request('GET', '/api/notifications', authenticated: true),
    );
  }

  static Future<void> markNotificationsRead() async {
    await _request('PATCH', '/api/notifications/read', authenticated: true);
  }

  static Future<void> report({
    required String targetType,
    required String targetId,
    required String reason,
    String details = '',
  }) async {
    await _request(
      'POST',
      '/api/reports',
      authenticated: true,
      body: {
        'targetType': targetType,
        'targetId': targetId,
        'reason': reason,
        'details': details,
      },
    );
  }

  static Future<void> logout() async {
    try {
      await _storage.delete(key: _tokenKey);
    } on PlatformException {
      throw const KariyerApiException('Oturum güvenli biçimde kapatılamadı.');
    }
  }

  static Future<bool> hasSession() async => (await _readToken()) != null;

  static Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = false,
  }) async {
    final uri = _endpoint(path);
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) headers['Content-Type'] = 'application/json';
    if (authenticated) {
      final token = await _readToken();
      if (token == null) {
        throw const KariyerApiException('Devam etmek için önce giriş yapın.');
      }
      headers['Authorization'] = 'Bearer $token';
    }

    late final http.Response response;
    try {
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 20));
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const KariyerApiException('Sunucu zamanında yanıt vermedi.');
    } on http.ClientException {
      throw const KariyerApiException(
        'Sunucuya bağlanılamadı. İnternet bağlantınızı kontrol edin.',
      );
    }

    dynamic decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        throw const KariyerApiException('Sunucu geçersiz bir yanıt döndürdü.');
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = decoded is Map<String, dynamic>
          ? decoded['message']?.toString()
          : null;
      throw KariyerApiException(message ?? 'İstek tamamlanamadı.');
    }
    return decoded;
  }

  static Uri _endpoint(String path) {
    final baseUrl = Uri.tryParse(_configuredBaseUrl);
    if (baseUrl == null ||
        !baseUrl.hasAuthority ||
        baseUrl.host.isEmpty ||
        baseUrl.host.contains('<') ||
        baseUrl.host.contains('>')) {
      throw const KariyerApiException(
        'API adresi yapılandırılmamış. Uygulamayı API_BASE_URL ile derleyin.',
      );
    }

    final localHosts = {'localhost', '127.0.0.1', '10.0.2.2'};
    final resolvedBaseUrl =
        kDebugMode &&
            defaultTargetPlatform == TargetPlatform.android &&
            (baseUrl.host == 'localhost' || baseUrl.host == '127.0.0.1')
        ? baseUrl.replace(host: '10.0.2.2')
        : baseUrl;
    final isLocalHttp =
        resolvedBaseUrl.scheme == 'http' &&
        localHosts.contains(resolvedBaseUrl.host);
    if (resolvedBaseUrl.scheme != 'https' && !isLocalHttp) {
      throw const KariyerApiException(
        'API adresi üretimde HTTPS kullanmalıdır.',
      );
    }
    return resolvedBaseUrl.resolve(path);
  }

  static Future<Map<String, dynamic>> _saveSession(dynamic response) async {
    final data = _asMap(response);
    final token = data['token'];
    if (token is! String || token.isEmpty) {
      throw const KariyerApiException('Sunucu oturum anahtarını döndürmedi.');
    }
    final user = _asMap(data['user']);
    try {
      await _storage.write(key: _tokenKey, value: token);
    } on PlatformException {
      throw const KariyerApiException('Oturum güvenli biçimde kaydedilemedi.');
    }
    return user;
  }

  static Future<String?> _readToken() async {
    try {
      return await _storage.read(key: _tokenKey);
    } on PlatformException {
      throw const KariyerApiException('Güvenli oturum bilgisi okunamadı.');
    }
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    throw const KariyerApiException(
      'Sunucu beklenen veri biçimini döndürmedi.',
    );
  }

  static List<Map<String, dynamic>> _asList(dynamic value) {
    if (value is List) {
      return value.whereType<Map<String, dynamic>>().toList(growable: false);
    }
    throw const KariyerApiException('Sunucu beklenen listeyi döndürmedi.');
  }
}

class KariyerApiException implements Exception {
  const KariyerApiException(this.message);

  final String message;

  @override
  String toString() => message;
}
