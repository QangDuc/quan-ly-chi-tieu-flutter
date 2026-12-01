import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/services/app_settings_storage_service.dart';

class UserProfileState {
  final String displayName;
  final String bio;
  final int avatarColor;

  const UserProfileState({
    this.displayName = '',
    this.bio = '',
    this.avatarColor = 0xFF0F7B5F,
  });

  UserProfileState copyWith({
    String? displayName,
    String? bio,
    int? avatarColor,
  }) {
    return UserProfileState(
      displayName: displayName ?? this.displayName,
      bio: bio ?? this.bio,
      avatarColor: avatarColor ?? this.avatarColor,
    );
  }

  /// Trả về chữ cái viết tắt cho ảnh đại diện (Avatar).
  static String initialsFor({required String displayName, String? email}) {
    final trimmedName = displayName.trim();
    if (trimmedName.isNotEmpty) {
      final parts = trimmedName
          .split(RegExp(r'\s+'))
          .where((p) => p.isNotEmpty)
          .toList();
      if (parts.length >= 2) {
        return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
      }
      return parts.first[0].toUpperCase();
    }
    final trimmedEmail = (email ?? '').trim();
    if (trimmedEmail.isNotEmpty) {
      return trimmedEmail[0].toUpperCase();
    }
    return 'KH';
  }
}

class UserProfileNotifier extends Notifier<UserProfileState> {
  @override
  UserProfileState build() {
    final persisted = ref.read(persistedAppSettingsProvider);
    final resolvedColor =
        AppColors.accountPalette.contains(persisted.profileAvatarColor)
        ? persisted.profileAvatarColor
        : AppColors.accountPalette.first;
    return UserProfileState(
      displayName: persisted.profileDisplayName,
      bio: persisted.profileBio,
      avatarColor: resolvedColor,
    );
  }

  void updateProfile({
    required String displayName,
    required String bio,
    required int avatarColor,
  }) {
    final next = UserProfileState(
      displayName: displayName.trim(),
      bio: bio.trim(),
      avatarColor: avatarColor,
    );
    state = next;
    AppSettingsStorageService.update(
      (s) => s.copyWith(
        profileDisplayName: next.displayName,
        profileBio: next.bio,
        profileAvatarColor: next.avatarColor,
      ),
    );
  }

  void resetProfile() {
    final defaultColor = AppColors.accountPalette.first;
    state = UserProfileState(avatarColor: defaultColor);
    AppSettingsStorageService.update(
      (s) => s.copyWith(
        profileDisplayName: '',
        profileBio: '',
        profileAvatarColor: defaultColor,
      ),
    );
  }
}

final userProfileProvider =
    NotifierProvider<UserProfileNotifier, UserProfileState>(
      UserProfileNotifier.new,
    );
