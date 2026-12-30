import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

class KariyerApi {
  KariyerApi._();

  static const _configuredBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://buildlab-api.onrender.com',
  );

  static String get baseUrl => _configuredBaseUrl;

  static Future<List<Map<String, dynamic>>> careers() async {
    final response = await _request('GET', '/api/careers');
    if (response is! List) {
      throw const KariyerApiException(
        'Sunucu kariyer listesini beklenen biçimde döndürmedi.',
      );
    }
    return response.whereType<Map<String, dynamic>>().toList();
  }

  static Future<Map<String, dynamic>> career(String idOrSlug) async {
    final response = await _request(
      'GET',
      '/api/careers/${Uri.encodeComponent(idOrSlug)}',
    );
    if (response is! Map<String, dynamic>) {
      throw const KariyerApiException(
        'Sunucu kariyer bilgisini beklenen biçimde döndürmedi.',
      );
    }
    return response;
  }

  static Future<List<Map<String, dynamic>>> records(
    String path, {
    Duration timeout = const Duration(seconds: 15),
    String? idToken,
  }) async {
    final response = await _request(
      'GET',
      path,
      timeout: timeout,
      idToken: idToken,
    );
    if (response is! List) {
      throw const KariyerApiException(
        'Sunucu listeyi beklenen biçimde döndürmedi.',
      );
    }
    return response.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  static Future<List<Map<String, dynamic>>> blockedUsers({
    required String idToken,
  }) => records('/api/users/me/blocked', idToken: idToken);

  static Future<void> setBlocked({
    required String idToken,
    required String userId,
    required bool blocked,
  }) async {
    await _request(
      'POST',
      '/api/users/${Uri.encodeComponent(userId)}/block',
      idToken: idToken,
      body: {'blocked': blocked},
    );
  }

  static Future<void> report({
    required String idToken,
    String? userId,
    String? postId,
    required String reason,
    String detail = '',
  }) async {
    await _request(
      'POST',
      '/api/reports',
      idToken: idToken,
      body: {
        'userId': userId,
        'postId': postId,
        'reason': reason,
        'detail': detail,
      },
    );
  }

  static Future<List<Map<String, dynamic>>> notifications({
    required String idToken,
  }) async {
    final response = await _request(
      'GET',
      '/api/notifications',
      idToken: idToken,
    );
    if (response is! List) {
      throw const KariyerApiException(
        'Bildirimler beklenen biçimde alınamadı.',
      );
    }
    return response.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  static Future<void> readNotifications({required String idToken}) async {
    await _request('PATCH', '/api/notifications/read', idToken: idToken);
  }

  static Future<void> registerPushToken({required String idToken, required String token}) async {
    await _request('POST', '/api/push-tokens', idToken: idToken, body: {'token': token});
  }

  static Future<void> removePushToken({required String idToken, required String token}) async {
    await _request('DELETE', '/api/push-tokens', idToken: idToken, body: {'token': token});
  }

  static Future<List<Map<String, dynamic>>> myPosts({
    required String idToken,
  }) async {
    final response = await _request(
      'GET',
      '/api/users/me/posts',
      idToken: idToken,
    );
    if (response is! List)
      throw const KariyerApiException('Gönderilerin alınamadı.');
    return response.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  static Future<List<Map<String, dynamic>>> conversations({
    required String idToken,
  }) async {
    final response = await _request(
      'GET',
      '/api/conversations',
      idToken: idToken,
    );
    if (response is! List)
      throw const KariyerApiException('Sohbetler alınamadı.');
    return response.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  static Future<List<Map<String, dynamic>>> searchUsers({
    required String idToken,
    required String query,
  }) async {
    final response = await _request(
      'GET',
      '/api/users?search=${Uri.encodeQueryComponent(query)}',
      idToken: idToken,
    );
    if (response is! List)
      throw const KariyerApiException('Kullanıcılar alınamadı.');
    return response.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  static Future<Map<String, dynamic>> mySocial({
    required String idToken,
  }) async {
    final response = await _request(
      'GET',
      '/api/users/me/social',
      idToken: idToken,
    );
    if (response is! Map<String, dynamic>) {
      throw const KariyerApiException('Takip bilgileri alınamadı.');
    }
    return response;
  }

  static Future<Map<String, dynamic>> userProfile({
    required String idToken,
    required String userId,
  }) async {
    final response = await _request(
      'GET',
      '/api/users/${Uri.encodeComponent(userId)}',
      idToken: idToken,
    );
    if (response is! Map<String, dynamic>)
      throw const KariyerApiException('Profil alınamadı.');
    return response;
  }

  static Future<Map<String, dynamic>> updateProfile({
    required String idToken,
    required Map<String, dynamic> profile,
    Uint8List? avatarBytes,
    bool removeAvatar = false,
  }) async {
    dynamic response;
    if (avatarBytes == null && !removeAvatar) {
      response = await _request(
        'PATCH',
        '/api/users/me/profile',
        idToken: idToken,
        body: profile,
      );
    } else {
      final request = http.MultipartRequest(
        'PATCH',
        Uri.parse(baseUrl).resolve('/api/users/me/profile'),
      )..headers['Authorization'] = 'Bearer $idToken';
      for (final entry in profile.entries) {
        request.fields[entry.key] = entry.value is String
            ? entry.value as String
            : jsonEncode(entry.value);
      }
      if (removeAvatar) request.fields['removeAvatar'] = 'true';
      if (avatarBytes != null) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'image',
            avatarBytes,
            filename: 'profile.png',
            contentType: MediaType('image', 'png'),
          ),
        );
      }
      try {
        final result = await http.Response.fromStream(
          await request.send().timeout(const Duration(seconds: 60)),
        ).timeout(const Duration(seconds: 60));
        response = jsonDecode(result.body);
        if (result.statusCode < 200 || result.statusCode >= 300) {
          throw KariyerApiException(
            response is Map
                ? response['message']?.toString() ?? 'Profil kaydedilemedi.'
                : 'Profil kaydedilemedi.',
          );
        }
      } on KariyerApiException {
        rethrow;
      } catch (_) {
        throw const KariyerApiException(
          'Profil fotoğrafı kaydedilemedi. Bağlantını kontrol et.',
        );
      }
    }
    if (response is! Map<String, dynamic>) {
      throw const KariyerApiException('Profil kaydedilemedi.');
    }
    return response;
  }

  static Future<void> deleteAccount({required String idToken}) async {
    await _request(
      'DELETE',
      '/api/users/me',
      idToken: idToken,
      body: {'confirm': 'DELETE'},
    );
  }

  static Future<Map<String, dynamic>> projectDetail(String id, {String? idToken}) async {
    final result = await _request(
      'GET',
      '/api/projects/${Uri.encodeComponent(id)}/detail',
      idToken: idToken,
    );
    if (result is! Map<String, dynamic>)
      throw const KariyerApiException('Proje alınamadı.');
    return result;
  }

  static Future<Map<String, dynamic>> projectAction({
    required String idToken,
    required String id,
    String? comment,
  }) async {
    final result = await _request(
      'POST',
      '/api/projects/${Uri.encodeComponent(id)}/${comment == null ? 'like' : 'comments'}',
      idToken: idToken,
      body: {if (comment != null) 'text': comment},
    );
    if (result is! Map<String, dynamic>)
      throw const KariyerApiException('İşlem tamamlanamadı.');
    return result;
  }

  static Future<Map<String, dynamic>> toggleFollow({
    required String idToken,
    required String userId,
    required bool followed,
  }) async {
    final response = await _request(
      'POST',
      '/api/users/${Uri.encodeComponent(userId)}/follow',
      idToken: idToken,
      body: {'followed': followed},
    );
    if (response is! Map<String, dynamic>)
      throw const KariyerApiException('Takip işlemi tamamlanamadı.');
    return response;
  }

  static Future<Map<String, dynamic>> createConversation({
    required String idToken,
    required String userId,
  }) async {
    final response = await _request(
      'POST',
      '/api/conversations',
      idToken: idToken,
      body: {'userId': userId},
    );
    if (response is! Map<String, dynamic>)
      throw const KariyerApiException('Sohbet açılamadı.');
    return response;
  }

  static Future<void> deleteConversation({
    required String idToken,
    required String conversationId,
  }) async {
    await _request('DELETE', '/api/conversations/${Uri.encodeComponent(conversationId)}', idToken: idToken);
  }

  static Future<List<Map<String, dynamic>>> conversationMessages({
    required String idToken,
    required String conversationId,
  }) async {
    final response = await _request(
      'GET',
      '/api/conversations/${Uri.encodeComponent(conversationId)}/messages',
      idToken: idToken,
    );
    if (response is! List)
      throw const KariyerApiException('Mesajlar alınamadı.');
    return response.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  static Future<void> readConversation({
    required String idToken,
    required String conversationId,
  }) async {
    await _request('PATCH', '/api/conversations/${Uri.encodeComponent(conversationId)}/read',
        idToken: idToken);
  }

  static Future<void> deleteMessage({
    required String idToken,
    required String conversationId,
    required String messageId,
    required bool forEveryone,
  }) async {
    await _request(
      'DELETE',
      '/api/conversations/${Uri.encodeComponent(conversationId)}/messages/${Uri.encodeComponent(messageId)}?scope=${forEveryone ? 'everyone' : 'me'}',
      idToken: idToken,
    );
  }

  static Future<Map<String, dynamic>> sendMessage({
    required String idToken,
    required String conversationId,
    required String text,
  }) async {
    final response = await _request(
      'POST',
      '/api/conversations/${Uri.encodeComponent(conversationId)}/messages',
      idToken: idToken,
      body: {'text': text},
    );
    if (response is! Map<String, dynamic>)
      throw const KariyerApiException('Mesaj gönderilemedi.');
    return response;
  }

  static Future<void> sendChatMedia({
    required String idToken,
    required String conversationId,
    required Uint8List bytes,
    required String filename,
    required String mimeType,
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse(baseUrl).resolve('/api/conversations/${Uri.encodeComponent(conversationId)}/messages'),
    )..headers['Authorization'] = 'Bearer $idToken';
    request.files.add(http.MultipartFile.fromBytes(
      'media', bytes, filename: filename, contentType: MediaType.parse(mimeType),
    ));
    try {
      final response = await http.Response.fromStream(await request.send().timeout(const Duration(seconds: 90)));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw const KariyerApiException('Dosya gönderilemedi.');
      }
    } on KariyerApiException { rethrow; }
    catch (_) { throw const KariyerApiException('Dosya gönderilemedi. Yeniden dene.'); }
  }

  static Future<Uint8List> chatMedia({
    required String idToken, required String conversationId, required String messageId,
  }) async {
    final response = await http.get(
      Uri.parse(baseUrl).resolve('/api/conversations/${Uri.encodeComponent(conversationId)}/messages/${Uri.encodeComponent(messageId)}/media'),
      headers: {'Authorization': 'Bearer $idToken'},
    ).timeout(const Duration(seconds: 45));
    if (response.statusCode != 200) throw const KariyerApiException('Dosya açılamadı.');
    return response.bodyBytes;
  }

  static Future<void> deleteProject({required String idToken, required String id}) async {
    await _request('DELETE', '/api/projects/${Uri.encodeComponent(id)}', idToken: idToken);
  }

  static Future<Map<String, dynamic>> createPost({
    required String idToken,
    required String content,
    Uint8List? imageBytes,
    String? imageName,
    String? imageMimeType,
    List<Map<String, dynamic>> attachments = const [],
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse(baseUrl).resolve('/api/posts'),
    )..headers['Authorization'] = 'Bearer $idToken';
    request.fields['content'] = content;
    if (imageBytes != null) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'image',
          imageBytes,
          filename: imageName ?? 'photo.jpg',
          contentType: MediaType.parse(imageMimeType ?? 'image/jpeg'),
        ),
      );
    }
    for (final attachment in attachments) {
      final bytes = attachment['bytes'];
      if (bytes is! Uint8List) continue;
      request.files.add(
        http.MultipartFile.fromBytes(
          'attachments',
          bytes,
          filename: attachment['name']?.toString() ?? 'belge.pdf',
          contentType: MediaType.parse(
            attachment['mimeType']?.toString() ?? 'application/pdf',
          ),
        ),
      );
    }

    final streamedResponse = await request.send().timeout(
      const Duration(seconds: 45),
    );
    final responseText = await streamedResponse.stream.bytesToString();
    final decoded = responseText.isEmpty ? null : jsonDecode(responseText);
    if (streamedResponse.statusCode < 200 ||
        streamedResponse.statusCode >= 300) {
      final message = decoded is Map<String, dynamic>
          ? (decoded['message'] ?? 'Gönderi kaydedilemedi.')
          : 'Gönderi kaydedilemedi.';
      throw KariyerApiException(message.toString());
    }
    if (decoded is! Map<String, dynamic>) {
      throw const KariyerApiException(
        'Sunucu gönderiyi beklenen biçimde döndürmedi.',
      );
    }
    return decoded;
  }

  static Future<Map<String, dynamic>> createProject({
    required String idToken,
    required String title,
    required String description,
    required List<String> techStack,
    String repoUrl = '',
    String liveUrl = '',
  }) async {
    final response = await _request(
      'POST',
      '/api/projects',
      idToken: idToken,
      body: {
        'title': title,
        'description': description,
        'techStack': techStack,
        'repoUrl': repoUrl,
        'liveUrl': liveUrl,
      },
    );
    if (response is! Map<String, dynamic>) {
      throw const KariyerApiException(
        'Sunucu projeyi beklenen biçimde döndürmedi.',
      );
    }
    return response;
  }

  static Future<Map<String, dynamic>> togglePostLike({
    required String idToken,
    required String postId,
  }) async {
    final response = await _request(
      'POST',
      '/api/posts/${Uri.encodeComponent(postId)}/like',
      idToken: idToken,
      body: const {},
    );
    if (response is! Map<String, dynamic>) {
      throw const KariyerApiException('Beğeni kaydedilemedi.');
    }
    return response;
  }

  static Future<dynamic> postRequest(
    String method,
    String path, {
    required String idToken,
    Map<String, dynamic>? body,
  }) => _request(method, path, idToken: idToken, body: body);

  static Future<Map<String, dynamic>> saveComposerPost({
    required String idToken,
    String? postId,
    required Map<String, String> fields,
    required List<Uint8List> images,
    List<Map<String, dynamic>> attachments = const [],
  }) async {
    final path = postId == null
        ? '/api/posts'
        : '/api/posts/${Uri.encodeComponent(postId)}';
    final request =
        http.MultipartRequest(
            postId == null ? 'POST' : 'PATCH',
            Uri.parse(baseUrl).resolve(path),
          )
          ..headers['Authorization'] = 'Bearer $idToken'
          ..fields.addAll(fields);
    for (var i = 0; i < images.length; i++) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'images',
          images[i],
          filename: 'photo-$i.png',
          contentType: MediaType('image', 'png'),
        ),
      );
    }
    for (final attachment in attachments) {
      final bytes = attachment['bytes'];
      if (bytes is! Uint8List) continue;
      request.files.add(
        http.MultipartFile.fromBytes(
          'attachments',
          bytes,
          filename: attachment['name']?.toString() ?? 'belge.pdf',
          contentType: MediaType.parse(
            attachment['mimeType']?.toString() ?? 'application/pdf',
          ),
        ),
      );
    }
    try {
      final response = await http.Response.fromStream(
        await request.send().timeout(const Duration(seconds: 60)),
      ).timeout(const Duration(seconds: 60));
      final decoded = jsonDecode(response.body);
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          decoded is! Map<String, dynamic>) {
        throw KariyerApiException(
          decoded is Map
              ? decoded['message']?.toString() ?? 'Gönderi kaydedilemedi.'
              : 'Gönderi kaydedilemedi.',
        );
      }
      return decoded;
    } on KariyerApiException {
      rethrow;
    } catch (_) {
      throw const KariyerApiException(
        'Gönderi kaydedilemedi. Bağlantını kontrol et.',
      );
    }
  }

  static Future<Map<String, dynamic>> addPostComment({
    required String idToken,
    required String postId,
    required String text,
  }) async {
    final response = await _request(
      'POST',
      '/api/posts/${Uri.encodeComponent(postId)}/comments',
      idToken: idToken,
      body: {'text': text},
    );
    if (response is! Map<String, dynamic>) {
      throw const KariyerApiException('Yorum kaydedilemedi.');
    }
    return response;
  }

  static Future<Map<String, dynamic>> runCode({
    required String language,
    required String code,
    String stdin = '',
  }) async {
    final response = await _request(
      'POST',
      '/api/code/run',
      body: {'language': language, 'code': code, 'stdin': stdin},
      timeout: const Duration(seconds: 75),
    );
    if (response is! Map<String, dynamic>) {
      throw const KariyerApiException(
        'Sunucu kod sonucunu beklenen biçimde döndürmedi.',
      );
    }
    return response;
  }

  static Future<List<Map<String, dynamic>>> codeLanguages() async {
    final response = await _request('GET', '/api/code/languages');
    if (response is! List) {
      throw const KariyerApiException('Kod dilleri listesi alınamadı.');
    }
    return response.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  static Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? idToken,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final client = http.Client();
    try {
      final request = http.Request(method, Uri.parse(baseUrl).resolve(path));
      request.headers['Content-Type'] = 'application/json';
      if (idToken != null) {
        request.headers['Authorization'] = 'Bearer $idToken';
      }
      if (body != null) request.body = jsonEncode(body);
      final streamedResponse = await client
          .send(request)
          .timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamedResponse)
          .timeout(timeout);
      final text = response.body;
      final decoded = text.isEmpty ? null : jsonDecode(text);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = decoded is Map<String, dynamic>
            ? (decoded['message'] ??
                  decoded['error'] ??
                  'Sunucu isteği tamamlayamadı.')
            : 'Sunucu isteği tamamlayamadı.';
        throw KariyerApiException('$message (${response.statusCode})');
      }
      return decoded;
    } on KariyerApiException {
      rethrow;
    } on http.ClientException {
      throw KariyerApiException(
        'Sunucuya şu anda bağlanılamıyor. İnternet bağlantını kontrol edip yeniden dene.',
      );
    } on TimeoutException {
      throw KariyerApiException(
        'Sunucu yanıt vermedi. Daha sonra tekrar dene.',
      );
    } on FormatException {
      throw KariyerApiException('Sunucu geçerli JSON yanıtı döndürmedi.');
    } catch (error) {
      throw KariyerApiException('İstek tamamlanamadı: $error');
    } finally {
      client.close();
    }
  }
}

class KariyerApiException implements Exception {
  const KariyerApiException(this.message);

  final String message;

  @override
  String toString() => message;
}
