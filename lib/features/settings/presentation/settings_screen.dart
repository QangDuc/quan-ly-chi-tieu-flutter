import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/services/app_lock_service.dart';

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.light;

  void setThemeMode(ThemeMode mode) {
    state = mode;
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

    final isDark = themeMode == ThemeMode.dark;
    final isEn = AppStrings.isEnglish(locale);

    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.settingsTitle(locale))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. Dark Mode
          Card(
            child: SwitchListTile(
              key: const Key('dark_mode_switch'),
              title: Text(AppStrings.darkModeTitle(locale)),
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
          Card(
            child: ListTile(
              leading: const Icon(Icons.language),
              title: Text(AppStrings.languageTitle(locale)),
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
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  key: const Key('app_lock_switch'),
                  title: Text(AppStrings.appLockTitle(locale)),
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
        ],
      ),
    );
  }
}
