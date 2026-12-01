import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/services/app_lock_service.dart';
import '../../../core/services/app_settings_storage_service.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_card.dart';
import '../../../data/repositories/drift_finance_repository.dart';
import '../../cloud_sync/services/supabase_sync_service.dart';
import '../services/json_backup_service.dart';
import '../services/user_profile_service.dart';

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final isDark = ref.read(persistedAppSettingsProvider).isDarkMode;
    return isDark ? ThemeMode.dark : ThemeMode.light;
  }

  void setThemeMode(ThemeMode mode) {
    state = mode;
    AppSettingsStorageService.update(
      (s) => s.copyWith(isDarkMode: mode == ThemeMode.dark),
    );
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(appLocaleProvider);
    final lockState = ref.watch(appLockProvider);
    final syncState = ref.watch(cloudSyncProvider);
    final profile = ref.watch(userProfileProvider);

    final isDark = themeMode == ThemeMode.dark;
    final isEn = AppStrings.isEnglish(locale);
    final profileInitials = UserProfileState.initialsFor(
      displayName: profile.displayName,
      email: syncState.session?.email,
    );
    final profileTitle = profile.displayName.isNotEmpty
        ? profile.displayName
        : AppStrings.accountManagementTitle(locale);
    final profileSubtitle = syncState.isAuthenticated
        ? syncState.session!.email
        : AppStrings.accountManagementSubtitleGuest(locale);

    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.settingsTitle(locale))),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          // 0. Quản lý Tài khoản Cá nhân (Hồ sơ, Đăng nhập, Đổi mật khẩu)
          AppCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              key: const Key('open_account_profile_tile'),
              leading: CircleAvatar(
                backgroundColor: Color(profile.avatarColor),
                foregroundColor: AppColors.onPrimary,
                child: Text(
                  profileInitials,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              title: Text(
                profileTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                profileSubtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/account-profile'),
            ),
          ),
          const SizedBox(height: 12),

          // 1. Dark Mode
          AppCard(
            padding: EdgeInsets.zero,
            child: SwitchListTile(
              key: const Key('dark_mode_switch'),
              secondary: CircleAvatar(
                backgroundColor: Theme.of(context).colorScheme.primary
                    .withValues(alpha: 0.14),
                foregroundColor: Theme.of(context).colorScheme.primary,
                child: Icon(
                  isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
                ),
              ),
              title: Text(
                AppStrings.darkModeTitle(locale),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(AppStrings.darkModeSubtitle(locale)),
              value: isDark,
              onChanged: (value) {
                ref
                    .read(themeModeProvider.notifier)
                    .setThemeMode(value ? ThemeMode.dark : ThemeMode.light);
              },
            ),
          ),
          const SizedBox(height: 12),

          // 2. Đa ngôn ngữ vi / en
          AppCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.infoFor(context)
                    .withValues(alpha: 0.14),
                foregroundColor: AppColors.infoFor(context),
                child: const Icon(Icons.language),
              ),
              title: Text(
                AppStrings.languageTitle(locale),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(isEn ? 'English (en_US)' : 'Tiếng Việt (vi_VN)'),
              trailing: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'vi', label: Text('VI')),
                  ButtonSegment(value: 'en', label: Text('EN')),
                ],
                selected: {isEn ? 'en' : 'vi'},
                onSelectionChanged: (selection) {
                  final code = selection.first;
                  ref
                      .read(appLocaleProvider.notifier)
                      .setLocale(
                        code == 'en'
                            ? const Locale('en', 'US')
                            : const Locale('vi', 'VN'),
                      );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 3. Khóa ứng dụng local_auth
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  key: const Key('app_lock_switch'),
                  secondary: CircleAvatar(
                    backgroundColor: AppColors.warningFor(context)
                        .withValues(alpha: 0.14),
                    foregroundColor: AppColors.warningFor(context),
                    child: const Icon(Icons.fingerprint),
                  ),
                  title: Text(
                    AppStrings.appLockTitle(locale),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(AppStrings.appLockSubtitle(locale)),
                  value: lockState.isEnabled,
                  onChanged: (val) {
                    ref.read(appLockProvider.notifier).setEnabled(val);
                  },
                ),
                if (lockState.isEnabled)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        key: const Key('lock_now_button'),
                        onPressed: () {
                          ref.read(appLockProvider.notifier).lockNow();
                        },
                        icon: const Icon(Icons.lock_outline),
                        label: Text(
                          isEn ? 'Lock App Now' : 'Khóa ứng dụng ngay',
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 4. Đồng bộ đám mây Supabase (Auth + PostgreSQL)
          AppCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              key: const Key('open_cloud_sync_tile'),
              leading: CircleAvatar(
                backgroundColor:
                    (syncState.isAuthenticated
                            ? AppColors.incomeFor(context)
                            : AppColors.infoFor(context))
                        .withValues(alpha: 0.14),
                foregroundColor: syncState.isAuthenticated
                    ? AppColors.incomeFor(context)
                    : AppColors.infoFor(context),
                child: Icon(
                  syncState.isAuthenticated
                      ? Icons.cloud_done_outlined
                      : Icons.cloud_sync_outlined,
                ),
              ),
              title: Text(
                AppStrings.cloudSyncTitle(locale),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                syncState.isAuthenticated
                    ? '${syncState.session!.email}${syncState.useDemoBackend ? ' (Demo)' : ''}'
                    : AppStrings.cloudSyncSubtitleDisconnected(locale),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/cloud-sync'),
            ),
          ),
          const SizedBox(height: 12),

          // 5. Sao lưu & Khôi phục JSON (Offline)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: Theme.of(context).colorScheme.primary
                          .withValues(alpha: 0.14),
                      foregroundColor: Theme.of(context).colorScheme.primary,
                      child: const Icon(Icons.save_alt_outlined),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppStrings.jsonBackupTitle(locale),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            AppStrings.jsonBackupSubtitle(locale),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('export_json_backup_button'),
                        onPressed: () async {
                          final repo = ref.read(financeRepositoryProvider);
                          try {
                            await JsonBackupService.exportAndShareBackup(repo);
                          } catch (e) {
                            if (context.mounted) {
                              final jsonText =
                                  await JsonBackupService.generateBackupJson(
                                    repo,
                                  );
                              await Clipboard.setData(
                                ClipboardData(text: jsonText),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isEn
                                          ? 'Backup JSON copied to clipboard.'
                                          : 'Đã sao chép bản sao lưu JSON vào bộ nhớ tạm.',
                                    ),
                                  ),
                                );
                              }
                            }
                          }
                        },
                        icon: const Icon(Icons.upload_file_outlined),
                        label: Text(AppStrings.exportJsonLabel(locale)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        key: const Key('restore_json_backup_button'),
                        onPressed: () =>
                            _showRestoreJsonDialog(context, ref, isEn),
                        icon: const Icon(Icons.download_outlined),
                        label: Text(AppStrings.restoreJsonLabel(locale)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showRestoreJsonDialog(
    BuildContext context,
    WidgetRef ref,
    bool isEn,
  ) async {
    final controller = TextEditingController();
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            isEn ? 'Restore from JSON Backup' : 'Khôi phục từ bản sao lưu JSON',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  key: const Key('restore_json_input'),
                  controller: controller,
                  maxLines: 6,
                  decoration: InputDecoration(
                    labelText: isEn ? 'Paste backup JSON' : 'Dán nội dung JSON',
                    hintText: '{"version": 1, "accounts": [...]}',
                  ),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    errorText!,
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(isEn ? 'Cancel' : 'Hủy'),
            ),
            FilledButton(
              key: const Key('confirm_restore_json_button'),
              onPressed: () async {
                final raw = controller.text.trim();
                if (raw.isEmpty) {
                  setDialogState(
                    () => errorText = isEn
                        ? 'Please paste backup JSON.'
                        : 'Vui lòng dán nội dung JSON.',
                  );
                  return;
                }
                try {
                  final repo = ref.read(financeRepositoryProvider);
                  final count = await JsonBackupService.restoreFromBackupJson(
                    repo,
                    raw,
                  );
                  if (ctx.mounted) {
                    Navigator.of(ctx).pop();
                  }
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          isEn
                              ? 'Restored $count records successfully.'
                              : 'Đã khôi phục $count bản ghi từ JSON.',
                        ),
                      ),
                    );
                  }
                } catch (e) {
                  setDialogState(() => errorText = '$e');
                }
              },
              child: Text(isEn ? 'Restore' : 'Khôi phục'),
            ),
          ],
        ),
      ),
    );
  }
}
