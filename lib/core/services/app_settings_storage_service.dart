import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class PersistedSupabaseSession {
  final String userId;
  final String email;
  final String accessToken;
  final String? refreshToken;

  const PersistedSupabaseSession({
    required this.userId,
    required this.email,
    required this.accessToken,
    this.refreshToken,
  });

  Map<String, dynamic> toJson() => {
    'user_id': userId,
    'email': email,
    'access_token': accessToken,
    'refresh_token': refreshToken,
  };

  factory PersistedSupabaseSession.fromJson(Map<String, dynamic> json) {
    return PersistedSupabaseSession(
      userId: json['user_id'] as String,
      email: json['email'] as String,
      accessToken: json['access_token'] as String,
      refreshToken: json['refresh_token'] as String?,
    );
  }
}

class PersistedAppSettings {
  final bool isDarkMode;
  final String languageCode;
  final bool appLockEnabled;
  final String supabaseUrl;
  final String supabaseAnonKey;
  final bool useDemoBackend;
  final bool autoSyncEnabled;
  final String profileDisplayName;
  final String profileBio;
  final int profileAvatarColor;
  final PersistedSupabaseSession? session;

  const PersistedAppSettings({
    this.isDarkMode = false,
    this.languageCode = 'vi',
    this.appLockEnabled = false,
    this.supabaseUrl = '',
    this.supabaseAnonKey = '',
    this.useDemoBackend = true,
    this.autoSyncEnabled = true,
    this.profileDisplayName = '',
    this.profileBio = '',
    this.profileAvatarColor = 0xFF0F7B5F,
    this.session,
  });

  PersistedAppSettings copyWith({
    bool? isDarkMode,
    String? languageCode,
    bool? appLockEnabled,
    String? supabaseUrl,
    String? supabaseAnonKey,
    bool? useDemoBackend,
    bool? autoSyncEnabled,
    String? profileDisplayName,
    String? profileBio,
    int? profileAvatarColor,
    PersistedSupabaseSession? session,
    bool clearSession = false,
  }) {
    return PersistedAppSettings(
      isDarkMode: isDarkMode ?? this.isDarkMode,
      languageCode: languageCode ?? this.languageCode,
      appLockEnabled: appLockEnabled ?? this.appLockEnabled,
      supabaseUrl: supabaseUrl ?? this.supabaseUrl,
      supabaseAnonKey: supabaseAnonKey ?? this.supabaseAnonKey,
      useDemoBackend: useDemoBackend ?? this.useDemoBackend,
      autoSyncEnabled: autoSyncEnabled ?? this.autoSyncEnabled,
      profileDisplayName: profileDisplayName ?? this.profileDisplayName,
      profileBio: profileBio ?? this.profileBio,
      profileAvatarColor: profileAvatarColor ?? this.profileAvatarColor,
      session: clearSession ? null : (session ?? this.session),
    );
  }

  Map<String, dynamic> toJson() => {
    'is_dark_mode': isDarkMode,
    'language_code': languageCode,
    'app_lock_enabled': appLockEnabled,
    'supabase_url': supabaseUrl,
    'supabase_anon_key': supabaseAnonKey,
    'use_demo_backend': useDemoBackend,
    'auto_sync_enabled': autoSyncEnabled,
    'profile_display_name': profileDisplayName,
    'profile_bio': profileBio,
    'profile_avatar_color': profileAvatarColor,
    'session': session?.toJson(),
  };

  factory PersistedAppSettings.fromJson(Map<String, dynamic> json) {
    final rawSession = json['session'];
    PersistedSupabaseSession? parsedSession;
    if (rawSession is Map<String, dynamic> &&
        rawSession['user_id'] is String &&
        rawSession['email'] is String &&
        rawSession['access_token'] is String) {
      parsedSession = PersistedSupabaseSession.fromJson(rawSession);
    }
    return PersistedAppSettings(
      isDarkMode: json['is_dark_mode'] as bool? ?? false,
      languageCode: json['language_code'] as String? ?? 'vi',
      appLockEnabled: json['app_lock_enabled'] as bool? ?? false,
      supabaseUrl: json['supabase_url'] as String? ?? '',
      supabaseAnonKey: json['supabase_anon_key'] as String? ?? '',
      useDemoBackend: json['use_demo_backend'] as bool? ?? true,
      autoSyncEnabled: json['auto_sync_enabled'] as bool? ?? true,
      profileDisplayName: json['profile_display_name'] as String? ?? '',
      profileBio: json['profile_bio'] as String? ?? '',
      profileAvatarColor:
          (json['profile_avatar_color'] as num?)?.toInt() ?? 0xFF0F7B5F,
      session: parsedSession,
    );
  }
}

class AppSettingsStorageService {
  AppSettingsStorageService._();

  static const String _fileName = 'app_settings.json';

  static Future<File?> _resolveFile({
    Future<Directory> Function()? directoryOverride,
  }) async {
    try {
      final dir = directoryOverride != null
          ? await directoryOverride()
          : await getApplicationDocumentsDirectory();
      return File(p.join(dir.path, _fileName));
    } catch (_) {
      return null;
    }
  }

  static Future<PersistedAppSettings> load({
    Future<Directory> Function()? directoryOverride,
  }) async {
    try {
      final file = await _resolveFile(directoryOverride: directoryOverride);
      if (file == null || !await file.exists()) {
        return const PersistedAppSettings();
      }
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        return const PersistedAppSettings();
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return PersistedAppSettings.fromJson(decoded);
      }
    } catch (_) {
      // Bỏ qua lỗi đọc tệp hoặc môi trường test không có path_provider
    }
    return const PersistedAppSettings();
  }

  static Future<void> save(
    PersistedAppSettings settings, {
    Future<Directory> Function()? directoryOverride,
  }) async {
    try {
      final file = await _resolveFile(directoryOverride: directoryOverride);
      if (file == null) return;
      await file.writeAsString(jsonEncode(settings.toJson()));
    } catch (_) {
      // Bỏ qua trong môi trường unit/widget test
    }
  }

  static Future<void> update(
    PersistedAppSettings Function(PersistedAppSettings current) transform, {
    Future<Directory> Function()? directoryOverride,
  }) async {
    final current = await load(directoryOverride: directoryOverride);
    final next = transform(current);
    await save(next, directoryOverride: directoryOverride);
  }
}

final persistedAppSettingsProvider = Provider<PersistedAppSettings>((ref) {
  return const PersistedAppSettings();
});
