import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Wadiq Backend API Service
/// Centralized HTTP client for communicating with the Node.js backend proxy.
/// All media uploads go through this service → Backend → Telegram.
class WadiqApiService {
  WadiqApiService._();
  static final WadiqApiService instance = WadiqApiService._();

  static const _secureStorage = FlutterSecureStorage();
  static const String _keyAccessToken = 'wadiq_jwt_access_token';
  static const String _keyRefreshToken = 'wadiq_jwt_refresh_token';

  static const String defaultProductionBackendUrl = String.fromEnvironment(
    'BACKEND_URL',
    defaultValue: 'https://3343-rosy.vercel.app',
  );

  /// Base URL for the backend API.
  String _baseUrl = defaultProductionBackendUrl;

  String get baseUrl => _baseUrl;

  /// Initialize with the backend URL.
  /// Call this in main() before runApp().
  Future<void> init({String? backendUrl}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUrl = prefs.getString('wadiq_custom_backend_url');

      // Purge any stored localhost/127.0.0.1 dev URLs
      if (savedUrl != null &&
          (savedUrl.contains('localhost') || savedUrl.contains('127.0.0.1') || savedUrl.contains(':8080'))) {
        await prefs.remove('wadiq_custom_backend_url');
      }

      if (backendUrl != null && backendUrl.isNotEmpty) {
        _baseUrl = backendUrl;
      } else if (savedUrl != null &&
          savedUrl.isNotEmpty &&
          !savedUrl.contains('localhost') &&
          !savedUrl.contains('127.0.0.1') &&
          !savedUrl.contains(':8080')) {
        _baseUrl = savedUrl;
      } else if (kIsWeb) {
        try {
          final origin = Uri.base.origin;
          if (origin.isNotEmpty && !origin.startsWith('file:') && origin != 'null') {
            if (origin.contains('localhost') || origin.contains('127.0.0.1') || origin.contains(':8080')) {
              // Probe local Node backend server (server.js) before falling back to production
              bool localApiOk = false;
              try {
                final probe = await http
                    .get(Uri.parse('$origin/api/health'))
                    .timeout(const Duration(seconds: 2));
                if (probe.statusCode == 200 && probe.body.contains('"status"')) {
                  localApiOk = true;
                }
              } catch (_) {}
              _baseUrl = localApiOk ? origin : defaultProductionBackendUrl;
            } else {
              _baseUrl = origin;
            }
          } else {
            _baseUrl = defaultProductionBackendUrl;
          }
        } catch (_) {
          _baseUrl = defaultProductionBackendUrl;
        }
      } else {
        // Physical mobile device default - HTTPS production
        _baseUrl = defaultProductionBackendUrl;
      }

      if (_baseUrl.endsWith('/')) {
        _baseUrl = _baseUrl.substring(0, _baseUrl.length - 1);
      }
    } catch (_) {
      _baseUrl = defaultProductionBackendUrl;
    }
    debugPrint('[WadiqAPI] Initialized with baseUrl: $_baseUrl');
  }

  Future<void> setBackendUrl(String newUrl) async {
    final clean = newUrl.trim();
    if (clean.isEmpty) return;
    _baseUrl = clean.endsWith('/') ? clean.substring(0, clean.length - 1) : clean;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('wadiq_custom_backend_url', _baseUrl);
    } catch (_) {}
    debugPrint('[WadiqAPI] Updated baseUrl: $_baseUrl');
  }

  /// Build full URL for an API endpoint
  String _url(String path) {
    if (path.startsWith('http')) return path;
    return '$_baseUrl$path';
  }

  /// Build full URL for a media file (for display in Image/Video widgets)
  String getMediaUrl(String fileIdOrUrl) {
    if (fileIdOrUrl.isEmpty) return '';
    final clean = fileIdOrUrl.trim();
    if (clean.startsWith('data:')) return clean;

    // If it contains /api/media/, extract the path and prepend current _baseUrl
    if (clean.contains('/api/media/')) {
      final idx = clean.indexOf('/api/media/');
      var path = clean.substring(idx);
      if (path.endsWith('/')) {
        path = path.substring(0, path.length - 1);
      }
      return '$_baseUrl$path';
    }

    // Full 3rd-party URL (e.g. googleapis, dicebear, etc.)
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return clean;
    }

    // Raw file ID
    return '$_baseUrl/api/media/$clean';
  }

  /// Health check — verify backend is reachable
  Future<Map<String, dynamic>?> healthCheck() async {
    try {
      final response = await http.get(Uri.parse(_url('/api/health')))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('[WadiqAPI] Health check failed: $e');
    }
    return null;
  }

  /// High-performance direct binary stream upload (Bypasses Base64 overhead)
  /// Sends raw bytes as binary stream to /api/media/upload-binary
  Future<MediaUploadResult?> uploadBinary(
    Uint8List bytes, {
    String fileName = 'file.bin',
    String category = 'image',
    String? mimeType,
    String? ownerUsername,
    void Function(double progress)? onProgress,
  }) async {
    try {
      final detectedMime = mimeType ?? _mimeFromFileName(fileName);
      final token = await getAccessToken();

      final uri = Uri.parse(_url('/api/media/upload-binary'));
      final request = http.Request('POST', uri);

      request.headers['Content-Type'] = detectedMime;
      request.headers['x-file-name'] = Uri.encodeComponent(fileName);
      request.headers['x-category'] = category;
      request.headers['x-mime-type'] = detectedMime;
      if (ownerUsername != null && ownerUsername.isNotEmpty) {
        request.headers['x-owner-username'] = ownerUsername;
      }
      if (token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }

      request.bodyBytes = bytes;

      final streamedResponse = await request.send().timeout(const Duration(seconds: 180));
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        if (json['ok'] == true && json['fileId'] != null) {
          return MediaUploadResult(
            fileId: json['fileId'] as String,
            url: json['url'] as String? ?? '/api/media/${json['fileId']}',
            storageProvider: json['storageProvider'] as String? ?? 'unknown',
            mimeType: json['mimeType'] as String? ?? detectedMime,
            sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? bytes.length,
          );
        }
      }

      debugPrint('[WadiqAPI] Binary upload failed: ${response.statusCode} ${response.body}');
    } catch (e) {
      debugPrint('[WadiqAPI] Binary upload error: $e');
    }
    return null;
  }

  /// Upload media (image/video/audio) to backend → Telegram
  /// [data] can be:
  ///   - Base64 data URL string (data:image/jpeg;base64,...)
  ///   - Raw Base64 string
  ///   - Uint8List bytes (will be converted to Base64)
  /// Returns the upload result with fileId and url, or null on failure.
  Future<MediaUploadResult?> uploadMedia({
    required dynamic data,
    String fileName = 'upload.jpg',
    String category = 'image',
    String ownerUsername = 'anon',
  }) async {
    try {
      String base64Data;

      if (data is Uint8List) {
        // Detect mime type from file extension
        final mime = _mimeFromFileName(fileName);
        base64Data = 'data:$mime;base64,${base64Encode(data)}';
      } else if (data is String) {
        base64Data = data;
      } else {
        debugPrint('[WadiqAPI] Unsupported data type: ${data.runtimeType}');
        return null;
      }

      final headers = await _authHeaders();
      final response = await http.post(
        Uri.parse(_url('/api/media/upload')),
        headers: headers,
        body: jsonEncode({
          'data': base64Data,
          'fileName': fileName,
          'category': category,
          'ownerUsername': ownerUsername,
        }),
      ).timeout(const Duration(seconds: 120));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        if (json['ok'] == true && json['fileId'] != null) {
          return MediaUploadResult(
            fileId: json['fileId'] as String,
            url: json['url'] as String? ?? '/api/media/${json['fileId']}',
            storageProvider: json['storageProvider'] as String? ?? 'unknown',
            mimeType: json['mimeType'] as String? ?? 'application/octet-stream',
            sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
          );
        }
      }

      debugPrint('[WadiqAPI] Upload failed: ${response.statusCode} ${response.body}');
    } catch (e) {
      debugPrint('[WadiqAPI] Upload error: $e');
    }
    return null;
  }

  /// Upload image bytes and return the display URL
  /// Uses direct binary upload with legacy fallback
  Future<String?> uploadImageBytes(Uint8List bytes, {
    String fileName = 'image.jpg',
    String ownerUsername = 'anon',
  }) async {
    // 1. Try high-performance direct binary stream upload
    final binaryRes = await uploadBinary(
      bytes,
      fileName: fileName,
      category: 'image',
      ownerUsername: ownerUsername,
    );
    if (binaryRes != null) return binaryRes.url;

    // 2. Fallback to legacy Base64 JSON
    final result = await uploadMedia(
      data: bytes,
      fileName: fileName,
      category: 'image',
      ownerUsername: ownerUsername,
    );
    if (result != null) {
      return result.url;
    }

    // 3. Offline / unauthenticated local data-URL fallback (up to 5 MB)
    if (bytes.length <= 5 * 1024 * 1024) {
      final mime = _mimeFromFileName(fileName);
      return 'data:$mime;base64,${base64Encode(bytes)}';
    }
    return null;
  }

  /// Upload a Base64 data URL and return the relative API path (/api/media/fileId)
  Future<String?> uploadBase64Image(String dataUrl, {
    String fileName = 'image.jpg',
    String ownerUsername = 'anon',
  }) async {
    try {
      final comma = dataUrl.indexOf(',');
      final b64 = comma != -1 ? dataUrl.substring(comma + 1) : dataUrl;
      final bytes = base64Decode(b64);
      return uploadImageBytes(bytes, fileName: fileName, ownerUsername: ownerUsername);
    } catch (_) {
      final result = await uploadMedia(
        data: dataUrl,
        fileName: fileName,
        category: 'image',
        ownerUsername: ownerUsername,
      );
      if (result != null) {
        return result.url;
      }
      return null;
    }
  }

  /// Upload video and return the relative API path (/api/media/fileId)
  /// Uses direct binary stream upload with progress support
  Future<String?> uploadVideoBytes(Uint8List bytes, {
    String fileName = 'video.mp4',
    String ownerUsername = 'anon',
    void Function(double progress)? onProgress,
  }) async {
    final binaryRes = await uploadBinary(
      bytes,
      fileName: fileName,
      category: 'reel',
      mimeType: 'video/mp4',
      ownerUsername: ownerUsername,
      onProgress: onProgress,
    );
    if (binaryRes != null) return binaryRes.url;

    final result = await uploadMedia(
      data: bytes,
      fileName: fileName,
      category: 'reel',
      ownerUsername: ownerUsername,
    );
    if (result != null) {
      return result.url;
    }
    return null;
  }

  /// Upload recorded voice note bytes to Telegram voiceNotes channel & return /api/media/<fileId>
  Future<String?> uploadVoiceBytes(
    Uint8List bytes, {
    String fileName = 'voice_note.webm',
    String mimeType = 'audio/webm',
    String ownerUsername = 'anon',
  }) async {
    final binaryRes = await uploadBinary(
      bytes,
      fileName: fileName,
      category: 'voice',
      mimeType: mimeType,
      ownerUsername: ownerUsername,
    );
    if (binaryRes != null) return binaryRes.url;

    final dataUrl = 'data:$mimeType;base64,${base64Encode(bytes)}';
    final result = await uploadMedia(
      data: dataUrl,
      fileName: fileName,
      category: 'voice',
      ownerUsername: ownerUsername,
    );
    if (result != null) return result.url;
    return null;
  }

  /// Asynchronously update user profile avatar on backend
  Future<bool> updateUserAvatar(String avatarUrl) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/auth/avatar')),
        headers: headers,
        body: jsonEncode({'avatarUrl': avatarUrl}),
      ).timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        return json['ok'] == true;
      }
    } catch (e) {
      debugPrint('[WadiqAPI] Update avatar error: $e');
    }
    return false;
  }

  /// Initiate a call session via Agora
  Future<Map<String, dynamic>?> initiateCall({
    required String caller,
    required String receiver,
    bool isVideo = false,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(_url('/api/calls/initiate')),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'caller': caller,
          'receiver': receiver,
          'isVideo': isVideo,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('[WadiqAPI] Call initiation error: $e');
    }
    return null;
  }

  // --- SECURE TOKENS ---
  Future<String?> getAccessToken() async {
    try {
      return await _secureStorage.read(key: _keyAccessToken);
    } catch (_) {
      return null;
    }
  }

  Future<String?> getRefreshToken() async {
    try {
      return await _secureStorage.read(key: _keyRefreshToken);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveTokens(String accessToken, String refreshToken) async {
    try {
      await _secureStorage.write(key: _keyAccessToken, value: accessToken);
      await _secureStorage.write(key: _keyRefreshToken, value: refreshToken);
    } catch (_) {}
  }

  Future<void> clearTokens() async {
    try {
      await _secureStorage.delete(key: _keyAccessToken);
      await _secureStorage.delete(key: _keyRefreshToken);
    } catch (_) {}
  }

  Future<Map<String, String>> _authHeaders([Map<String, String>? extra]) async {
    final headers = <String, String>{'Content-Type': 'application/json'};
    final token = await getAccessToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    if (extra != null) headers.addAll(extra);
    return headers;
  }

  // --- AUTHENTICATION ---
  Future<Map<String, dynamic>> registerUser({
    required String fullName,
    required String username,
    required String email,
    required String password,
    String role = 'طالب',
    String? avatarUrl,
  }) async {
    try {
      final res = await http.post(
        Uri.parse(_url('/api/auth/register')),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'fullName': fullName,
          'username': username,
          'email': email,
          'password': password,
          'role': role,
          'avatarUrl': avatarUrl,
        }),
      ).timeout(const Duration(seconds: 10));

      if (res.body.trim().startsWith('<')) {
        return {'success': false, 'error': 'تعذر الاتصال بخدمة التحقق من الخادم (HTML response).'};
      }

      final json = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && json['ok'] == true) {
        if (json['tokens'] != null) {
          final access = json['tokens']['accessToken']?.toString() ?? '';
          final refresh = json['tokens']['refreshToken']?.toString() ?? '';
          if (access.isNotEmpty) {
            await saveTokens(access, refresh);
          }
        }
        return {'success': true, 'user': json['user']};
      }
      return {'success': false, 'error': json['error'] ?? 'تعذر إنشاء الحساب.'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> syncOAuthUser({
    required String supabaseId,
    required String username,
    required String fullName,
    required String email,
    String? avatarUrl,
  }) async {
    try {
      final res = await http.post(
        Uri.parse(_url('/api/auth/oauth-sync')),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'supabaseId': supabaseId,
          'username': username,
          'fullName': fullName,
          'email': email,
          'avatarUrl': avatarUrl,
        }),
      ).timeout(const Duration(seconds: 10));

      if (res.body.trim().startsWith('<')) {
        return {'success': false};
      }
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && json['ok'] == true) {
        if (json['tokens'] != null) {
          final access = json['tokens']['accessToken']?.toString() ?? '';
          final refresh = json['tokens']['refreshToken']?.toString() ?? '';
          if (access.isNotEmpty) {
            await saveTokens(access, refresh);
          }
        }
        return {'success': true, 'user': json['user']};
      }
      return {'success': false};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> loginUser({
    required String usernameOrEmail,
    required String password,
  }) async {
    try {
      final res = await http.post(
        Uri.parse(_url('/api/auth/login')),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'usernameOrEmail': usernameOrEmail,
          'password': password,
        }),
      ).timeout(const Duration(seconds: 10));

      if (res.body.trim().startsWith('<')) {
        return {'success': false, 'error': 'تعذر الاتصال بخدمة التحقق من الخادم (HTML response).'};
      }

      final json = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && json['ok'] == true) {
        if (json['tokens'] != null) {
          final access = json['tokens']['accessToken']?.toString() ?? '';
          final refresh = json['tokens']['refreshToken']?.toString() ?? '';
          if (access.isNotEmpty) {
            await saveTokens(access, refresh);
          }
        }
        return {'success': true, 'user': json['user']};
      }
      return {'success': false, 'error': json['error'] ?? 'بيانات الدخول غير صحيحة.'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<void> logoutUser() async {
    try {
      final headers = await _authHeaders();
      await http.post(Uri.parse(_url('/api/auth/logout')), headers: headers)
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
    await clearTokens();
  }

  Future<Map<String, dynamic>> getSessions() async {
    try {
      final headers = await _authHeaders();
      final res = await http
          .get(Uri.parse(_url('/api/auth/sessions')), headers: headers)
          .timeout(const Duration(seconds: 10));
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && json['ok'] == true) {
        return {'ok': true, 'sessions': json['sessions'] ?? [], 'currentSessionId': json['currentSessionId']};
      }
      return {'ok': false, 'error': json['error'] ?? 'تعذر جلب الجلسات.'};
    } catch (e) {
      return {'ok': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> revokeSession(String sessionId) async {
    try {
      final headers = await _authHeaders();
      final res = await http
          .delete(Uri.parse(_url('/api/auth/sessions/$sessionId')), headers: headers)
          .timeout(const Duration(seconds: 10));
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      return {'ok': res.statusCode == 200 && json['ok'] == true, 'error': json['error'], 'message': json['message']};
    } catch (e) {
      return {'ok': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> revokeOtherSessions() async {
    try {
      final headers = await _authHeaders();
      final res = await http
          .post(Uri.parse(_url('/api/auth/sessions/revoke-others')), headers: headers)
          .timeout(const Duration(seconds: 10));
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      return {'ok': res.statusCode == 200 && json['ok'] == true, 'error': json['error'], 'message': json['message']};
    } catch (e) {
      return {'ok': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final headers = await _authHeaders();
      final res = await http
          .post(
            Uri.parse(_url('/api/auth/change-password')),
            headers: headers,
            body: jsonEncode({
              'currentPassword': currentPassword,
              'newPassword': newPassword,
            }),
          )
          .timeout(const Duration(seconds: 10));
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      return {'ok': res.statusCode == 200 && json['ok'] == true, 'error': json['error'], 'message': json['message']};
    } catch (e) {
      return {'ok': false, 'error': e.toString()};
    }
  }

  Future<bool> checkUserExists(String username) async {
    try {
      final clean = username.replaceAll('@', '').trim().toLowerCase();
      final res = await http.get(Uri.parse(_url('/api/auth/check-user?u=$clean')))
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        return json['exists'] == true;
      }
    } catch (_) {}
    return false;
  }

  // --- COMMENTS ---
  Future<List<Map<String, dynamic>>> getPostComments(String postId) async {
    try {
      final headers = await _authHeaders();
      final res = await http.get(Uri.parse(_url('/api/posts/$postId/comments')), headers: headers)
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        if (json['comments'] is List) {
          return (json['comments'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      }
    } catch (_) {}
    return [];
  }

  Future<bool> addPostComment(String postId, Map<String, dynamic> comment) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/posts/$postId/comments')),
        headers: headers,
        body: jsonEncode(comment),
      ).timeout(const Duration(seconds: 5));
      return res.statusCode == 200;
    } catch (_) {}
    return false;
  }

  /// Archive structured JSON event into the designated Telegram storage channel (1..41)
  Future<bool> logTelegramEvent({
    required String channelKey,
    required String summary,
    required Map<String, dynamic> payload,
    String? actor,
  }) async {
    try {
      final token = await getAccessToken();
      final res = await http.post(
        Uri.parse(_url('/api/storage/log-event')),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'channelKey': channelKey,
          'summary': summary,
          'actor': actor ?? 'app',
          'payload': payload,
        }),
      ).timeout(const Duration(seconds: 6));
      return res.statusCode == 200;
    } catch (_) {}
    return false;
  }

  Future<bool> saveUserChatToBackend(Map<String, dynamic> chatMap) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/storage/user-chats')),
        headers: headers,
        body: jsonEncode(chatMap),
      ).timeout(const Duration(seconds: 6));
      return res.statusCode == 200;
    } catch (_) {}
    return false;
  }

  Future<List<Map<String, dynamic>>> fetchUserChatsFromBackend(String username) async {
    try {
      final headers = await _authHeaders();
      final clean = Uri.encodeComponent(username.replaceAll('@', '').trim().toLowerCase());
      final res = await http
          .get(Uri.parse(_url('/api/storage/user-chats?username=$clean')), headers: headers)
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        if (json['conversations'] is List) {
          return (json['conversations'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      }
    } catch (_) {}
    return [];
  }

  Future<bool> saveChatMessageToBackend(Map<String, dynamic> msgMap) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/storage/chat-messages')),
        headers: headers,
        body: jsonEncode(msgMap),
      ).timeout(const Duration(seconds: 6));
      return res.statusCode == 200;
    } catch (_) {}
    return false;
  }

  Future<List<Map<String, dynamic>>> fetchChatMessagesFromBackend(String conversationId) async {
    try {
      final headers = await _authHeaders();
      final clean = Uri.encodeComponent(conversationId);
      final res = await http
          .get(Uri.parse(_url('/api/storage/chat-messages?conversationId=$clean')), headers: headers)
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        if (json['messages'] is List) {
          return (json['messages'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      }
    } catch (_) {}
    return [];
  }

  Future<List<Map<String, dynamic>>> searchPublicSpacesFromBackend(String query) async {
    try {
      final clean = Uri.encodeComponent(query.replaceAll('@', '').trim().toLowerCase());
      final res = await http
          .get(Uri.parse(_url('/api/storage/public-spaces?q=$clean')))
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        if (json['spaces'] is List) {
          return (json['spaces'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      }
    } catch (_) {}
    return [];
  }

  Future<Map<String, dynamic>?> joinChatOnBackend({
    required String conversationId,
    required String username,
    String? name,
  }) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/storage/join-chat')),
        headers: headers,
        body: jsonEncode({
          'conversationId': conversationId,
          'username': username.replaceAll('@', '').trim().toLowerCase(),
          if (name != null) 'name': name,
        }),
      ).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        if (json['conversation'] is Map) {
          return Map<String, dynamic>.from(json['conversation'] as Map);
        }
      }
    } catch (_) {}
    return null;
  }

  Future<bool> reactChatMessageOnBackend({
    required String conversationId,
    required String messageId,
    required String emoji,
    bool add = true,
  }) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/storage/react-message')),
        headers: headers,
        body: jsonEncode({
          'conversationId': conversationId,
          'messageId': messageId,
          'emoji': emoji,
          'add': add,
        }),
      ).timeout(const Duration(seconds: 6));
      return res.statusCode == 200;
    } catch (_) {}
    return false;
  }

  Future<bool> deleteChatMessageOnBackend(String conversationId, String messageId) async {
    try {
      final headers = await _authHeaders();
      final res = await http.delete(
        Uri.parse(_url('/api/storage/chat-messages?conversationId=${Uri.encodeComponent(conversationId)}&messageId=${Uri.encodeComponent(messageId)}')),
        headers: headers,
      ).timeout(const Duration(seconds: 6));
      return res.statusCode == 200;
    } catch (_) {}
    return false;
  }

  Future<bool> editChatMessageOnBackend(String conversationId, String messageId, String newContent) async {
    try {
      final headers = await _authHeaders();
      final res = await http.patch(
        Uri.parse(_url('/api/storage/chat-messages')),
        headers: headers,
        body: jsonEncode({
          'conversationId': conversationId,
          'messageId': messageId,
          'content': newContent,
        }),
      ).timeout(const Duration(seconds: 6));
      return res.statusCode == 200;
    } catch (_) {}
    return false;
  }

  Future<bool> markChatReadOnBackend(String conversationId) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/storage/chat-read')),
        headers: headers,
        body: jsonEncode({'conversationId': conversationId}),
      ).timeout(const Duration(seconds: 6));
      return res.statusCode == 200;
    } catch (_) {}
    return false;
  }

  Future<bool> leaveChatOnBackend(String conversationId) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/storage/leave-chat')),
        headers: headers,
        body: jsonEncode({'conversationId': conversationId}),
      ).timeout(const Duration(seconds: 6));
      return res.statusCode == 200;
    } catch (_) {}
    return false;
  }

  Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    try {
      final clean = Uri.encodeComponent(query.replaceAll('@', '').trim().toLowerCase());
      final res = await http
          .get(Uri.parse(_url('/api/auth/search-users?q=$clean')))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        if (json['users'] is List) {
          return (json['users'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      }
    } catch (_) {}
    return [];
  }

  Future<Map<String, dynamic>?> checkAppVersion() async {
    try {
      final res = await http.get(Uri.parse(_url('/api/app/version'))).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>?> reactToPost(String postId, String reaction) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/posts/$postId/react')),
        headers: headers,
        body: jsonEncode({'reaction': reaction}),
      ).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>?> repostPost(String postId) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/posts/$postId/repost')),
        headers: headers,
        body: jsonEncode({}),
      ).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>?> voteComment(String commentId, String voteType) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/comments/$commentId/vote')),
        headers: headers,
        body: jsonEncode({'voteType': voteType}),
      ).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  // --- NOTIFICATIONS ---
  Future<List<Map<String, dynamic>>> getNotifications(String username) async {
    try {
      final headers = await _authHeaders();
      final clean = username.replaceAll('@', '').trim().toLowerCase();
      final res = await http.get(Uri.parse(_url('/api/notifications/$clean')), headers: headers)
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        if (json['notifications'] is List) {
          return (json['notifications'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      }
    } catch (_) {}
    return [];
  }

  Future<bool> sendNotification({
    required String targetUsername,
    required String type,
    required String title,
    required String body,
    String? targetType,
    String? targetId,
  }) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/notifications')),
        headers: headers,
        body: jsonEncode({
          'targetUsername': targetUsername,
          'type': type,
          'title': title,
          'body': body,
          'targetType': targetType,
          'targetId': targetId,
        }),
      ).timeout(const Duration(seconds: 5));
      return res.statusCode == 200;
    } catch (_) {}
    return false;
  }

  Future<bool> markAllNotificationsRead() async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(Uri.parse(_url('/api/notifications/read-all')), headers: headers)
          .timeout(const Duration(seconds: 5));
      return res.statusCode == 200;
    } catch (_) {}
    return false;
  }

  Future<bool> markNotificationRead(String notifId) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/notifications/${Uri.encodeComponent(notifId)}/read')),
        headers: headers,
      ).timeout(const Duration(seconds: 5));
      return res.statusCode == 200;
    } catch (_) {}
    return false;
  }

  Future<bool> deleteNotification(String notifId) async {
    try {
      final headers = await _authHeaders();
      final res = await http.delete(
        Uri.parse(_url('/api/notifications/${Uri.encodeComponent(notifId)}')),
        headers: headers,
      ).timeout(const Duration(seconds: 5));
      return res.statusCode == 200;
    } catch (_) {}
    return false;
  }

  Future<bool> submitReport({
    required String targetType,
    required String targetId,
    required String reason,
    required String assignedTeam,
    String reporter = 'guest',
  }) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/reports')),
        headers: headers,
        body: jsonEncode({
          'targetType': targetType,
          'targetId': targetId,
          'reason': reason,
          'assignedTeam': assignedTeam,
          'reporter': reporter,
        }),
      ).timeout(const Duration(seconds: 8));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  String _mimeFromFileName(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    switch (ext) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      case 'bmp':
        return 'image/bmp';
      case 'webp':
        return 'image/webp';
      case 'mp4':
        return 'video/mp4';
      case 'webm':
        return 'video/webm';
      case 'mov':
        return 'video/quicktime';
      case 'mp3':
        return 'audio/mpeg';
      case 'ogg':
        return 'audio/ogg';
      case 'm4a':
        return 'audio/mp4';
      case 'aac':
        return 'audio/aac';
      case 'wav':
        return 'audio/wav';
      default:
        return 'application/octet-stream';
    }
  }

  /// Fetch posts via Node.js backend (bypasses client RLS and enriches author avatars)
  Future<List<Map<String, dynamic>>> fetchPostsFromServer() async {
    try {
      final headers = await _authHeaders();
      final res = await http.get(
        Uri.parse(_url('/api/posts')),
        headers: headers,
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final list = json['posts'] as List<dynamic>? ?? [];
        return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } catch (_) {}
    return [];
  }

  /// Create a post via Node.js backend (authoritative Supabase admin insert)
  Future<Map<String, dynamic>?> createPostOnServer({
    required String content,
    required List<String> mediaUrls,
    String? pollQuestion,
    List<String> pollOptions = const [],
  }) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/posts')),
        headers: headers,
        body: jsonEncode({
          'content': content,
          'media_urls': mediaUrls,
          'poll_question': pollQuestion,
          'poll_options': pollOptions,
        }),
      ).timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        if (json['ok'] == true && json['post'] is Map) {
          return Map<String, dynamic>.from(json['post'] as Map);
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> setChatTypingOnBackend(String conversationId, bool isTyping) async {
    try {
      final headers = await _authHeaders();
      await http.post(
        Uri.parse(_url('/api/storage/chat-typing')),
        headers: headers,
        body: jsonEncode({'conversationId': conversationId, 'isTyping': isTyping}),
      ).timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> getChatTypingAndPresence(String conversationId, {String? peerUsername}) async {
    try {
      final headers = await _authHeaders();
      final q = 'conversationId=${Uri.encodeQueryComponent(conversationId)}${peerUsername != null ? '&peer=${Uri.encodeQueryComponent(peerUsername)}' : ''}';
      final res = await http.get(
        Uri.parse(_url('/api/storage/chat-typing?$q')),
        headers: headers,
      ).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  Future<bool> pinMessageOnBackend(String conversationId, String? messageId, String? messageText) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/storage/pin-message')),
        headers: headers,
        body: jsonEncode({
          'conversationId': conversationId,
          'messageId': messageId,
          'messageText': messageText,
        }),
      ).timeout(const Duration(seconds: 6));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<int> incrementViewOnBackend(String conversationId, String messageId) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/storage/view-message')),
        headers: headers,
        body: jsonEncode({'conversationId': conversationId, 'messageId': messageId}),
      ).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        return (json['viewsCount'] as num?)?.toInt() ?? 1;
      }
    } catch (_) {}
    return 1;
  }

  // --- WADIQ RECOMMENDATION ENGINE INTEGRATION ---
  Future<List<String>> fetchRecommendedPostIds(String viewerUsername, {int limit = 60}) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/recommendations/posts')),
        headers: headers,
        body: jsonEncode({'viewerId': viewerUsername, 'limit': limit}),
      ).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final items = json['items'] as List<dynamic>? ?? [];
        return items.map((e) => (e as Map)['id']?.toString() ?? '').where((id) => id.isNotEmpty).toList();
      }
    } catch (_) {}
    return [];
  }

  Future<List<String>> fetchRecommendedReelIds(String viewerUsername, {int limit = 40}) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/recommendations/reels')),
        headers: headers,
        body: jsonEncode({'viewerId': viewerUsername, 'limit': limit}),
      ).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final items = json['items'] as List<dynamic>? ?? [];
        return items.map((e) => (e as Map)['id']?.toString() ?? '').where((id) => id.isNotEmpty).toList();
      }
    } catch (_) {}
    return [];
  }

  Future<List<Map<String, dynamic>>> fetchRecommendedAccounts(String viewerUsername, {int limit = 10}) async {
    try {
      final headers = await _authHeaders();
      final res = await http.post(
        Uri.parse(_url('/api/recommendations/accounts')),
        headers: headers,
        body: jsonEncode({'viewerId': viewerUsername, 'limit': limit}),
      ).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final list = json['suggestions'] as List<dynamic>? ?? [];
        return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } catch (_) {}
    return [];
  }

  void sendRecommendationSignal({
    required String userId,
    required String type,
    String? itemId,
    String? targetUserId,
    double? watchPercent,
    bool replayed = false,
  }) {
    () async {
      try {
        final headers = await _authHeaders();
        await http.post(
          Uri.parse(_url('/api/recommendations/signal')),
          headers: headers,
          body: jsonEncode({
            'userId': userId,
            'type': type,
            if (itemId != null) 'itemId': itemId,
            if (targetUserId != null) 'targetUserId': targetUserId,
            if (watchPercent != null) 'watchPercent': watchPercent,
            'replayed': replayed,
          }),
        ).timeout(const Duration(seconds: 4));
      } catch (_) {}
    }();
  }
}

/// Result from a successful media upload
class MediaUploadResult {
  final String fileId;
  final String url;
  final String storageProvider;
  final String mimeType;
  final int sizeBytes;

  MediaUploadResult({
    required this.fileId,
    required this.url,
    required this.storageProvider,
    required this.mimeType,
    required this.sizeBytes,
  });

  @override
  String toString() => 'MediaUploadResult(fileId: $fileId, url: $url, provider: $storageProvider)';
}
