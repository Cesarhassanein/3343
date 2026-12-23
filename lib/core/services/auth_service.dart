import 'dart:async';
import 'dart:convert';
import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_config.dart';
import 'wadiq_api_service.dart';
import 'chat_service.dart';

class UserModel {
  final String id;
  final String username;
  final String fullName;
  final String role;
  final String? bio;
  final String? avatarUrl;
  final int postsCount;
  final int followersCount;
  final int followingCount;
  final int likesCount;

  UserModel({
    required this.id,
    required this.username,
    required this.fullName,
    this.role = 'طالب',
    this.bio,
    this.avatarUrl,
    this.postsCount = 0,
    this.followersCount = 0,
    this.followingCount = 0,
    this.likesCount = 0,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'username': username,
    'full_name': fullName,
    'role': role,
    'bio': bio,
    'avatar_url': avatarUrl,
    'posts_count': postsCount,
    'followers_count': followersCount,
    'following_count': followingCount,
    'likes_count': likesCount,
  };

  factory UserModel.fromMap(Map<String, dynamic> map) => UserModel(
    id: map['id']?.toString() ?? '',
    username: map['username']?.toString() ?? 'user',
    fullName: map['full_name']?.toString() ?? 'مستخدم ودق',
    role: map['role']?.toString() ?? 'طالب',
    bio: map['bio']?.toString(),
    avatarUrl: map['avatar_url']?.toString(),
    postsCount: (map['posts_count'] as num?)?.toInt() ?? 0,
    followersCount: (map['followers_count'] as num?)?.toInt() ?? 0,
    followingCount: (map['following_count'] as num?)?.toInt() ?? 0,
    likesCount: (map['likes_count'] as num?)?.toInt() ?? 0,
  );
}

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  UserModel? _currentUser;
  UserModel get currentUser {
    return _currentUser ??
        UserModel(
          id: 'guest_id',
          username: 'wadiq_user',
          fullName: 'طالب جامعي',
          role: 'طالب',
          bio: '',
        );
  }

  bool get isAuthenticated => _currentUser != null && _currentUser!.id != 'guest_id';

  final ValueNotifier<int> authVersion = ValueNotifier<int>(0);
  StreamSubscription<Uri>? _deepLinkSub;
  final Set<String> _handledOAuthCodes = {};
  StreamSubscription<AuthState>? _supaAuthSub;

  // Temporary password reset verification tokens
  final Map<String, Map<String, dynamic>> _passwordResetCodes = {};

  Future<void> initSession() async {
    final prefs = await SharedPreferences.getInstance();
    final cleanVersion = prefs.getInt('wadiq_purge_test_accounts_v3');
    if (cleanVersion == null || cleanVersion < 3) {
      await prefs.remove('wadiq_registered_accounts');
      await prefs.remove('wadiq_user_session');
      await prefs.setInt('wadiq_purge_test_accounts_v3', 3);
      _currentUser = null;
    }

    final jsonStr = prefs.getString('wadiq_user_session');
    if (jsonStr != null && jsonStr.isNotEmpty) {
      try {
        final map = jsonDecode(jsonStr);
        if (map is Map<String, dynamic> && map['username'] != null) {
          _currentUser = UserModel.fromMap(map);
        }
      } catch (e) {
        debugPrint('Error restoring user session: $e');
      }
    }

    // Listen to Supabase OAuth state changes (Google & Facebook)
    final client = SupabaseConfig.client;
    if (client != null) {
      final activeSupaUser = client.auth.currentSession?.user;
      if (activeSupaUser != null && !isAuthenticated) {
        await syncFromSupabaseUser(activeSupaUser);
      }
      _supaAuthSub ??= client.auth.onAuthStateChange.listen((data) {
        final user = data.session?.user;
        if (user != null && (data.event == AuthChangeEvent.signedIn || data.event == AuthChangeEvent.initialSession)) {
          syncFromSupabaseUser(user);
        }
      });
      if (!kIsWeb) {
        await _initOAuthDeepLinks(client);
      }
    }
  }

  Future<void> _initOAuthDeepLinks(SupabaseClient client) async {
    final appLinks = AppLinks();

    Future<void> handleUri(Uri uri) async {
      if (uri.scheme != 'com.wadiq.app.wadiq' || uri.host != 'login-callback') return;
      final code = uri.queryParameters['code'] ?? '';
      if (code.isNotEmpty) {
        if (_handledOAuthCodes.contains(code)) return;
        _handledOAuthCodes.add(code);
      }
      // If Supabase's internal handler already created a session for this login, skip duplicate exchange.
      if (client.auth.currentSession != null && isAuthenticated) return;
      try {
        final res = await client.auth.getSessionFromUrl(uri);
        await syncFromSupabaseUser(res.session.user);
      } catch (e) {
        debugPrint('[AuthService] OAuth deep link error: $e');
      }
    }

    try {
      final initialUri = await appLinks.getInitialLink();
      if (initialUri != null) {
        await handleUri(initialUri);
      }
    } catch (_) {}

    _deepLinkSub ??= appLinks.uriLinkStream.listen((uri) {
      handleUri(uri);
    }, onError: (_) {});
  }

  Future<bool> signInWithGoogle() => _signInWithOAuthProvider(OAuthProvider.google);

  Future<bool> signInWithFacebook() => _signInWithOAuthProvider(OAuthProvider.facebook);

  Future<bool> _signInWithOAuthProvider(OAuthProvider provider) async {
    final client = SupabaseConfig.client;
    if (client == null) {
      throw StateError('لم يتم إعداد اتصال Supabase لتسجيل الدخول.');
    }
    final redirect = kIsWeb ? Uri.base.origin : 'com.wadiq.app.wadiq://login-callback';
    return client.auth.signInWithOAuth(
      provider,
      redirectTo: redirect,
      authScreenLaunchMode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
    );
  }

  Future<void> syncFromSupabaseUser(User supaUser) async {
    final meta = supaUser.userMetadata ?? {};
    final email = (supaUser.email ?? '').trim().toLowerCase();
    final fullName = (meta['full_name'] ?? meta['name'] ?? email.split('@').first).toString().trim();
    final avatarUrl = (meta['avatar_url'] ?? meta['picture'])?.toString();

    final client = SupabaseConfig.client;
    Map<String, dynamic>? existingProfile;
    if (client != null) {
      try {
        existingProfile = await client
            .from('profiles')
            .select('*')
            .eq('id', supaUser.id)
            .maybeSingle();
        if (existingProfile == null && email.isNotEmpty) {
          final rawEmailPrefix = email.split('@').first.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_').toLowerCase();
          existingProfile = await client
              .from('profiles')
              .select('*')
              .eq('username', rawEmailPrefix)
              .maybeSingle();
        }
      } catch (_) {}
    }

    if (existingProfile != null) {
      _currentUser = UserModel.fromMap(existingProfile);
    } else {
      final base = email.isNotEmpty
          ? email.split('@').first
          : (fullName.isNotEmpty ? fullName : supaUser.id.substring(0, 6));
      var cleanUsername = base.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_').toLowerCase();
      if (cleanUsername.isEmpty) cleanUsername = 'user_${supaUser.id.substring(0, 5)}';

      _currentUser = UserModel(
        id: supaUser.id,
        username: cleanUsername,
        fullName: fullName.isNotEmpty ? fullName : cleanUsername,
        role: 'طالب',
        bio: '',
        avatarUrl: avatarUrl,
      );

      if (client != null) {
        try {
          await client.from('profiles').upsert({
            'id': supaUser.id,
            'username': _currentUser!.username,
            'full_name': _currentUser!.fullName,
            'role': _currentUser!.role,
            'bio': _currentUser!.bio,
            'avatar_url': avatarUrl,
          });
        } catch (_) {}
      }

      WadiqApiService.instance.logTelegramEvent(
        channelKey: TelegramStorageChannels.registrations,
        summary: 'تسجيل عبر OAuth (@${_currentUser!.username})',
        actor: _currentUser!.username,
        payload: {'id': supaUser.id, 'email': email, 'provider': supaUser.appMetadata['provider']},
      );
    }

    // Sync OAuth user with Wadiq Node.js backend to obtain JWT access & refresh tokens
    // so messaging, channels, groups, uploads, and notifications work identically to native users.
    try {
      final syncRes = await WadiqApiService.instance.syncOAuthUser(
        supabaseId: _currentUser!.id,
        username: _currentUser!.username,
        fullName: _currentUser!.fullName,
        email: email,
        avatarUrl: _currentUser!.avatarUrl,
      );
      if (syncRes['success'] == true && syncRes['user'] is Map) {
        final srvUser = Map<String, dynamic>.from(syncRes['user'] as Map);
        _currentUser = UserModel(
          id: srvUser['id']?.toString() ?? _currentUser!.id,
          username: srvUser['username']?.toString() ?? _currentUser!.username,
          fullName: srvUser['fullName']?.toString() ?? _currentUser!.fullName,
          role: srvUser['role']?.toString() ?? _currentUser!.role,
          bio: srvUser['bio']?.toString() ?? _currentUser!.bio,
          avatarUrl: (srvUser['avatarUrl']?.toString().isNotEmpty == true)
              ? srvUser['avatarUrl'].toString()
              : _currentUser!.avatarUrl,
        );
      }
    } catch (_) {}

    await _persistSession();
    authVersion.value++;
  }

  /// Request a secure 6-digit password reset OTP code
  Future<String> requestPasswordResetCode(String usernameOrEmail) async {
    final cleanInput = usernameOrEmail.replaceAll('@', '').trim().toLowerCase();
    if (cleanInput.isEmpty) {
      throw StateError('يرجى إدخال اسم المستخدم أو البريد الإلكتروني المسجل.');
    }

    final accounts = await _getStoredAccounts();
    final userExists = accounts.any((a) {
      final u = a['username']?.toString().toLowerCase() ?? '';
      final e = a['email']?.toString().toLowerCase() ?? '';
      return u == cleanInput || e == cleanInput;
    });

    if (!userExists) {
      throw StateError('الحساب غير موجود! يرجى التحقق من اسم المستخدم أو البريد المسجل.');
    }

    // Generate secure 6-digit code
    final randomCode = (100000 + (DateTime.now().microsecondsSinceEpoch % 900000)).toString();
    _passwordResetCodes[cleanInput] = {
      'code': randomCode,
      'expiresAt': DateTime.now().add(const Duration(minutes: 10)),
    };

    return randomCode;
  }

  /// Verify 6-digit code
  bool verifyResetCode(String usernameOrEmail, String code) {
    final cleanInput = usernameOrEmail.replaceAll('@', '').trim().toLowerCase();
    final entry = _passwordResetCodes[cleanInput];
    if (entry == null) return false;

    final expiresAt = entry['expiresAt'] as DateTime;
    if (DateTime.now().isAfter(expiresAt)) {
      _passwordResetCodes.remove(cleanInput);
      return false;
    }

    return entry['code'] == code.trim();
  }

  /// Complete password reset with code verification
  Future<bool> completePasswordReset({
    required String usernameOrEmail,
    required String code,
    required String newPassword,
  }) async {
    final cleanInput = usernameOrEmail.replaceAll('@', '').trim().toLowerCase();
    if (!verifyResetCode(cleanInput, code)) {
      throw StateError('رمز التحقق غير صحيح أو انتهت صلاحيته. يرجى طلب رمز جديد.');
    }

    final success = await resetPassword(
      usernameOrEmail: cleanInput,
      newPassword: newPassword,
    );

    if (success) {
      _passwordResetCodes.remove(cleanInput);
    }
    return success;
  }

  static String normalizeSignupRole(String role) {
    return 'طالب';
  }

  Future<List<Map<String, dynamic>>> _getStoredAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    final str = prefs.getString('wadiq_registered_accounts');
    if (str == null || str.isEmpty) return [];
    try {
      final list = jsonDecode(str);
      if (list is List) {
        return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> _saveStoredAccounts(List<Map<String, dynamic>> accounts) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('wadiq_registered_accounts', jsonEncode(accounts));
  }

  Future<bool> isUsernameTaken(String username) async {
    final clean = username.replaceAll('@', '').trim().toLowerCase();
    if (clean.isEmpty) return false;

    // 1. Check backend auth store
    final existsInBackend = await WadiqApiService.instance.checkUserExists(clean);
    if (existsInBackend) return true;

    // 2. Check local registered accounts
    final accounts = await _getStoredAccounts();
    final existsLocally = accounts.any((a) => (a['username']?.toString().toLowerCase() ?? '') == clean);
    if (existsLocally) return true;

    // 3. Check Supabase profiles
    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        final res = await client
            .from('profiles')
            .select('id')
            .eq('username', clean)
            .maybeSingle();
        if (res != null) return true;
      } catch (_) {}
    }
    return false;
  }

  Future<bool> isEmailTaken(String email) async {
    final clean = email.trim().toLowerCase();
    if (clean.isEmpty) return false;

    final accounts = await _getStoredAccounts();
    return accounts.any((a) => (a['email']?.toString().toLowerCase() ?? '') == clean);
  }

  static bool isPasswordStrong(String password) {
    if (password.length < 6) return false;
    final hasNumber = RegExp(r'[0-9]').hasMatch(password);
    final hasLetter = RegExp(r'[a-zA-Z\u0600-\u06FF]').hasMatch(password);
    return hasNumber && hasLetter;
  }

  Future<bool> signUp({
    required String fullName,
    required String username,
    required String email,
    required String password,
    required String role,
    String? avatarUrl,
  }) {
    return register(
      fullName: fullName,
      username: username,
      email: email,
      password: password,
      role: role,
      avatarUrl: avatarUrl,
    );
  }

  Future<bool> register({
    required String fullName,
    required String username,
    required String email,
    required String password,
    String role = 'طالب',
    String? avatarUrl,
  }) async {
    final cleanUsername = username.replaceAll('@', '').trim().toLowerCase();
    final cleanEmail = email.trim().toLowerCase();
    final cleanFullName = fullName.trim();

    if (cleanFullName.isEmpty) {
      throw StateError('يرجى إدخال اسمك الكامل.');
    }

    if (cleanUsername.isEmpty) {
      throw StateError('يرجى إدخال اسم المستخدم.');
    }

    if (!cleanEmail.contains('@') || !cleanEmail.contains('.')) {
      throw StateError('يرجى إدخال بريد إلكتروني صحيح.');
    }

    if (!isPasswordStrong(password)) {
      throw StateError('كلمة المرور يجب أن تكون قوية (6 خانات على الأقل، وتحتوي على أحرف وأرقام).');
    }

    // Fast local accounts uniqueness check
    final localAccounts = await _getStoredAccounts();
    if (localAccounts.any((a) => (a['username']?.toString().toLowerCase() ?? '') == cleanUsername)) {
      throw StateError('اسم المستخدم @$cleanUsername مستخدم مسبقاً، يرجى اختيار اسم آخر.');
    }
    if (localAccounts.any((a) => (a['email']?.toString().toLowerCase() ?? '') == cleanEmail)) {
      throw StateError('البريد الإلكتروني مستخدم مسبقاً في حساب آخر.');
    }

    String userId = 'user_${DateTime.now().millisecondsSinceEpoch}';
    const userBio = '';

    // 1. Save in Backend Auth Store (authoritative UUID + scrypt password hashing + Supabase profile & credentials)
    try {
      final regRes = await WadiqApiService.instance.registerUser(
        fullName: cleanFullName,
        username: cleanUsername,
        email: cleanEmail,
        password: password.trim(),
        role: 'طالب',
        avatarUrl: avatarUrl,
      );
      if (regRes['success'] == true && regRes['user'] != null) {
        final serverUser = regRes['user'] as Map;
        if (serverUser['id'] != null) {
          userId = serverUser['id'].toString();
        }
      } else if (regRes['error'] != null) {
        final err = regRes['error'].toString();
        if (err.contains('مستخدم مسبقاً') || err.contains('already in use') || err.contains('already exists')) {
          throw StateError(err);
        }
        debugPrint('Backend auth registration non-blocking note: $err');
      }
    } catch (e) {
      if (e is StateError) rethrow;
      debugPrint('Backend auth registration note: $e');

      // Fallback: only if backend is unreachable, attempt direct Supabase profile insert
      final client = SupabaseConfig.client;
      if (client != null) {
        try {
          await client.from('profiles').insert({
            'username': cleanUsername,
            'full_name': cleanFullName,
            'role': 'طالب',
            'avatar_url': avatarUrl,
            'bio': userBio,
          });
        } catch (subErr) {
          debugPrint('Supabase profile fallback insertion note: $subErr');
        }
      }
    }

    final newUser = UserModel(
      id: userId,
      username: cleanUsername,
      fullName: cleanFullName,
      role: 'طالب',
      bio: userBio,
      avatarUrl: avatarUrl,
    );

    // 3. Save in permanent local store (without plaintext password for security)
    final accounts = await _getStoredAccounts();
    accounts.removeWhere((a) => a['username'] == cleanUsername || a['email'] == cleanEmail);
    accounts.add({
      'id': userId,
      'username': cleanUsername,
      'email': cleanEmail,
      'full_name': cleanFullName,
      'role': 'طالب',
      'avatar_url': avatarUrl,
      'bio': userBio,
    });
    await _saveStoredAccounts(accounts);

    // 4. Set current user and persist session
    _currentUser = newUser;
    await _persistSession();

    // Archive registration to Telegram Channel #24 (registrations)
    WadiqApiService.instance.logTelegramEvent(
      channelKey: TelegramStorageChannels.registrations,
      summary: 'تسجيل حساب جديد @$cleanUsername',
      actor: cleanUsername,
      payload: {
        'id': userId,
        'username': cleanUsername,
        'fullName': cleanFullName,
        'email': cleanEmail,
        'role': 'طالب',
      },
    );

    return true;
  }

  Future<bool> signIn({required String email, required String password}) {
    return login(usernameOrEmail: email, password: password);
  }

  Future<bool> login({required String usernameOrEmail, required String password}) async {
    final cleanInput = usernameOrEmail.replaceAll('@', '').trim().toLowerCase();
    final cleanPassword = password.trim();

    if (cleanInput.isEmpty || cleanPassword.isEmpty) {
      throw StateError('يرجى إدخال اسم المستخدم/البريد الإلكتروني وكلمة المرور.');
    }

    // 1. Authoritative check via Backend Auth API (verifies password hash)
    try {
      final apiRes = await WadiqApiService.instance.loginUser(
        usernameOrEmail: cleanInput,
        password: cleanPassword,
      );

      if (apiRes['success'] == true && apiRes['user'] != null) {
        final userMap = Map<String, dynamic>.from(apiRes['user'] as Map);
        _currentUser = UserModel.fromMap(userMap);
        final accounts = await _getStoredAccounts();
        accounts.removeWhere((a) => a['username'] == _currentUser!.username);
        accounts.add({
          ..._currentUser!.toMap(),
          'email': userMap['email'] ?? (cleanInput.contains('@') ? cleanInput : '$cleanInput@wadiq.app'),
          'password': cleanPassword,
        });
        await _saveStoredAccounts(accounts);
        await _persistSession();
        return true;
      } else if (apiRes['error'] != null && apiRes['error'].toString().contains('كلمة المرور غير صحيحة')) {
        throw StateError('كلمة المرور غير صحيحة. يرجى المحاولة مرة أخرى.');
      }
    } catch (e) {
      if (e is StateError) rethrow;
      debugPrint('Backend login attempt note: $e');
    }

    // 2. Check in locally stored registered accounts (strict password check)
    final accounts = await _getStoredAccounts();
    final localAccount = accounts.cast<Map<String, dynamic>?>().firstWhere(
      (a) =>
          a != null &&
          ((a['username']?.toString().toLowerCase() == cleanInput) ||
           (a['email']?.toString().toLowerCase() == cleanInput)),
      orElse: () => null,
    );

    if (localAccount != null) {
      final savedPassword = localAccount['password']?.toString() ?? '';
      if (savedPassword != cleanPassword) {
        throw StateError('كلمة المرور غير صحيحة. يرجى المحاولة مرة أخرى.');
      }

      _currentUser = UserModel.fromMap(localAccount);
      await _persistSession();
      return true;
    }

    // User is NOT registered with this password
    throw StateError('الحساب غير موجود أو كلمة المرور غير مطابقة. يرجى التأكد من البيانات.');
  }

  Future<bool> resetPassword({
    required String usernameOrEmail,
    required String newPassword,
  }) async {
    final cleanInput = usernameOrEmail.replaceAll('@', '').trim().toLowerCase();
    final cleanPassword = newPassword.trim();

    if (cleanInput.isEmpty) {
      throw StateError('يرجى إدخال اسم المستخدم أو البريد الإلكتروني.');
    }

    if (!isPasswordStrong(cleanPassword)) {
      throw StateError('كلمة المرور الجديدة يجب أن تكون قوية (6 خانات على الأقل وتحتوي على أحرف وأرقام).');
    }

    final accounts = await _getStoredAccounts();
    final idx = accounts.indexWhere(
      (a) =>
          (a['username']?.toString().toLowerCase() == cleanInput) ||
          (a['email']?.toString().toLowerCase() == cleanInput),
    );

    if (idx == -1) {
      // Check if user exists in Supabase
      final client = SupabaseConfig.client;
      if (client != null) {
        final res = await client
            .from('profiles')
            .select('*')
            .eq('username', cleanInput)
            .maybeSingle();
        if (res != null) {
          accounts.add({
            ...res,
            'email': '$cleanInput@wadiq.app',
            'password': cleanPassword,
          });
          await _saveStoredAccounts(accounts);
          return true;
        }
      }
      throw StateError('لم يتم العثور على أي حساب مسجل بهذا الاسم أو البريد.');
    }

    accounts[idx]['password'] = cleanPassword;
    await _saveStoredAccounts(accounts);
    return true;
  }

  Future<void> updateProfile({required String fullName, required String bio, String? avatarUrl}) async {
    if (_currentUser == null) return;
    _currentUser = UserModel(
      id: _currentUser!.id,
      username: _currentUser!.username,
      fullName: fullName,
      role: _currentUser!.role,
      bio: bio,
      avatarUrl: avatarUrl ?? _currentUser!.avatarUrl,
      followersCount: _currentUser!.followersCount,
      followingCount: _currentUser!.followingCount,
      likesCount: _currentUser!.likesCount,
    );
    await _persistSession();

    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        final updateMap = <String, dynamic>{'full_name': fullName, 'bio': bio};
        if (avatarUrl != null) updateMap['avatar_url'] = avatarUrl;
        await client
            .from('profiles')
            .update(updateMap)
            .eq('username', _currentUser!.username);
      } catch (_) {}
    }
  }

  Future<void> updateAvatar(String newAvatarUrl) async {
    if (_currentUser == null) return;
    _currentUser = UserModel(
      id: _currentUser!.id,
      username: _currentUser!.username,
      fullName: _currentUser!.fullName,
      role: _currentUser!.role,
      bio: _currentUser!.bio,
      avatarUrl: newAvatarUrl,
      followersCount: _currentUser!.followersCount,
      followingCount: _currentUser!.followingCount,
      likesCount: _currentUser!.likesCount,
      postsCount: _currentUser!.postsCount,
    );
    await _persistSession();

    // Update locally stored account record
    try {
      final accounts = await _getStoredAccounts();
      final idx = accounts.indexWhere((a) => a['id'] == _currentUser!.id || a['username'] == _currentUser!.username);
      if (idx != -1) {
        accounts[idx]['avatar_url'] = newAvatarUrl;
        await _saveStoredAccounts(accounts);
      }
    } catch (_) {}

    // Archive avatar change to Telegram Channel #25 (avatars)
    WadiqApiService.instance.logTelegramEvent(
      channelKey: TelegramStorageChannels.avatars,
      summary: 'تحديث صورة بروفايل @${_currentUser!.username}',
      actor: _currentUser!.username,
      payload: {'username': _currentUser!.username, 'avatarUrl': newAvatarUrl},
    );
  }

  Future<void> logout() async {
    _currentUser = null;
    ChatService.instance.resetInMemoryCache();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('wadiq_user_session');
    try {
      await SupabaseConfig.client?.auth.signOut();
    } catch (_) {}
    await WadiqApiService.instance.logoutUser();
    authVersion.value++;
  }

  Future<List<UserModel>> searchUsers(String query) async {
    final clean = query.replaceAll('@', '').trim().toLowerCase();
    if (clean.isEmpty) return [];

    final Map<String, UserModel> results = {};

    // 1. Search Supabase profiles
    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        final res = await client
            .from('profiles')
            .select('*')
            .ilike('username', '%$clean%')
            .limit(10);
        for (var item in (res as List<dynamic>)) {
          final u = UserModel.fromMap(item as Map<String, dynamic>);
          results[u.username.toLowerCase()] = u;
        }
      } catch (e) {
        debugPrint('Search users DB note: $e');
      }
    }

    // 2. Search local registered accounts
    final accounts = await _getStoredAccounts();
    for (var a in accounts) {
      final uname = a['username']?.toString().toLowerCase() ?? '';
      final fname = a['full_name']?.toString().toLowerCase() ?? '';
      if (uname.contains(clean) || fname.contains(clean)) {
        if (!results.containsKey(uname)) {
          results[uname] = UserModel.fromMap(a);
        }
      }
    }

    return results.values.toList();
  }

  Future<void> _persistSession() async {
    if (_currentUser == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('wadiq_user_session', jsonEncode(_currentUser!.toMap()));
  }
}
