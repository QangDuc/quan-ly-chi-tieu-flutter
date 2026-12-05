import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../services/supabase_sync_service.dart';

class CloudSyncScreen extends ConsumerStatefulWidget {
  const CloudSyncScreen({super.key});

  @override
  ConsumerState<CloudSyncScreen> createState() => _CloudSyncScreenState();
}

class _CloudSyncScreenState extends ConsumerState<CloudSyncScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _showConfigDialog(
    BuildContext context,
    CloudSyncState syncState,
  ) async {
    final urlController = TextEditingController(text: syncState.supabaseUrl);
    final keyController = TextEditingController(
      text: syncState.supabaseAnonKey,
    );
    var useDemo = syncState.useDemoBackend;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Cấu hình Supabase'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Dùng máy chủ Demo nội bộ'),
                      subtitle: const Text(
                        'Mô phỏng Supabase Auth + PostgreSQL khi chưa gắn Project thật',
                      ),
                      value: useDemo,
                      onChanged: (val) => setDialogState(() {
                        useDemo = val;
                        if (!useDemo) {
                          if (urlController.text.trim().isEmpty) {
                            urlController.text = SupabaseConfig.defaultUrl;
                          }
                          if (keyController.text.trim().isEmpty) {
                            keyController.text = SupabaseConfig.defaultAnonKey;
                          }
                        }
                      }),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      key: const Key('cloud_url_input'),
                      controller: urlController,
                      enabled: !useDemo,
                      decoration: const InputDecoration(
                        labelText: 'Supabase Project URL',
                        hintText: 'https://xxxx.supabase.co',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      key: const Key('cloud_anon_key_input'),
                      controller: keyController,
                      enabled: !useDemo,
                      decoration: const InputDecoration(
                        labelText: 'Supabase Anon Key',
                        hintText: 'eyJhbGciOi...',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  key: const Key('cloud_save_config_button'),
                  onPressed: () {
                    ref
                        .read(cloudSyncProvider.notifier)
                        .configureEndpoint(
                          url: urlController.text,
                          anonKey: keyController.text,
                          useDemoBackend: useDemo,
                        );
                    Navigator.of(ctx).pop();
                  },
                  child: const Text('Lưu cấu hình'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _handleAuth({required bool isSignUp}) async {
    FocusScope.of(context).unfocus();
    final notifier = ref.read(cloudSyncProvider.notifier);
    final email = _emailController.text;
    final password = _passwordController.text;

    final ok = isSignUp
        ? await notifier.signUp(email: email, password: password)
        : await notifier.signIn(email: email, password: password);

    if (ok && mounted) {
      final isEn = AppStrings.isEnglish(ref.read(appLocaleProvider));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isSignUp
                ? (isEn
                      ? 'Supabase account created & signed in.'
                      : 'Đã tạo tài khoản và đăng nhập Supabase.')
                : (isEn
                      ? 'Signed in to Supabase.'
                      : 'Đăng nhập Supabase thành công.'),
          ),
        ),
      );
    }
  }

  Future<void> _handleSync() async {
    FocusScope.of(context).unfocus();
    final result = await ref.read(cloudSyncProvider.notifier).syncNow();
    if (result != null && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(appLocaleProvider);
    final isEn = AppStrings.isEnglish(locale);
    final syncState = ref.watch(cloudSyncProvider);
    final theme = Theme.of(context);
    final timeFmt = DateFormat('dd/MM/yyyy HH:mm:ss');

    final isDemo = syncState.useDemoBackend;
    final statusColor = syncState.isAuthenticated
        ? AppColors.incomeFor(context)
        : AppColors.infoFor(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.cloudSyncTitle(locale)),
        actions: [
          IconButton(
            key: const Key('cloud_configure_button'),
            tooltip: isEn ? 'Configure Supabase' : 'Cấu hình Supabase',
            icon: const Icon(Icons.tune),
            onPressed: () => _showConfigDialog(context, syncState),
          ),
        ],
      ),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          // 1. Thẻ trạng thái kết nối Supabase
          HeroBalanceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      syncState.isAuthenticated
                          ? Icons.cloud_done_outlined
                          : Icons.cloud_queue_outlined,
                      color: AppColors.onBalanceCard,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        isDemo
                            ? (isEn
                                  ? 'Supabase Demo Cloud (In-Memory)'
                                  : 'Supabase Demo Cloud (Mô phỏng nội bộ)')
                            : 'Supabase PostgreSQL Cloud',
                        style: const TextStyle(
                          color: AppColors.onBalanceCard,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  syncState.isAuthenticated
                      ? '${isEn ? 'Signed in as' : 'Đang đăng nhập'}: ${syncState.session!.email}'
                      : (isEn
                            ? 'Not signed in • Local Drift SQLite ready'
                            : 'Chưa đăng nhập • Dữ liệu đang lưu cục bộ trên Drift SQLite'),
                  style: const TextStyle(
                    color: AppColors.onBalanceCardMuted,
                    fontSize: 13,
                  ),
                ),
                if (!isDemo && syncState.supabaseUrl.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    syncState.supabaseUrl,
                    style: const TextStyle(
                      color: AppColors.onBalanceCardMuted,
                      fontSize: 12,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    Chip(
                      backgroundColor: AppColors.onBalanceCardOverlay,
                      side: BorderSide.none,
                      label: Text(
                        syncState.lastSyncedAt != null
                            ? '${isEn ? 'Last sync' : 'Đồng bộ lúc'}: ${timeFmt.format(syncState.lastSyncedAt!)}'
                            : (isEn ? 'Never synced' : 'Chưa đồng bộ lần nào'),
                        style: AppTheme.tabularStyle(
                          const TextStyle(
                            color: AppColors.onBalanceCard,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    ActionChip(
                      backgroundColor: AppColors.onBalanceCardOverlay,
                      side: BorderSide.none,
                      avatar: const Icon(
                        Icons.settings_ethernet,
                        size: 16,
                        color: AppColors.onBalanceCard,
                      ),
                      label: Text(
                        isEn ? 'Endpoint Config' : 'Đổi URL / Chế độ',
                        style: const TextStyle(
                          color: AppColors.onBalanceCard,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () => _showConfigDialog(context, syncState),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (syncState.errorMessage != null) ...[
            const SizedBox(height: AppSpacing.md),
            AppCard(
              borderSide: BorderSide(color: AppColors.expenseFor(context)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.error_outline,
                    color: AppColors.expenseFor(context),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      syncState.errorMessage!,
                      style: TextStyle(
                        color: AppColors.expenseFor(context),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: AppSpacing.lg),

          // 2. Đăng nhập / Đăng ký hoặc Bảng điều khiển Đồng bộ
          if (!syncState.isAuthenticated) ...[
            SectionHeader(
              title: isEn ? 'Supabase Auth Account' : 'Tài khoản Supabase Auth',
            ),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    key: const Key('cloud_email_input'),
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Email',
                      hintText: 'sinhvien@example.com',
                      prefixIcon: const Icon(Icons.email_outlined),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    key: const Key('cloud_password_input'),
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: isEn ? 'Password' : 'Mật khẩu',
                      hintText: isEn
                          ? 'At least 6 characters'
                          : 'Ít nhất 6 ký tự',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        tooltip: _obscurePassword
                            ? (isEn ? 'Show password' : 'Hiện mật khẩu')
                            : (isEn ? 'Hide password' : 'Ẩn mật khẩu'),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SwitchListTile(
                    key: const Key('cloud_auto_sync_switch'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      isEn
                          ? 'Auto-sync changes'
                          : 'Tự động đồng bộ khi sửa dữ liệu',
                    ),
                    subtitle: Text(
                      isEn
                          ? 'Automatically push updates after saving transactions'
                          : 'Tự động đẩy dữ liệu lên Supabase sau khi thêm/sửa/xóa giao dịch',
                    ),
                    value: syncState.autoSyncEnabled,
                    onChanged: (val) => ref
                        .read(cloudSyncProvider.notifier)
                        .setAutoSyncEnabled(val),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FilledButton.icon(
                    key: const Key('cloud_sign_in_button'),
                    onPressed: syncState.isLoading
                        ? null
                        : () => _handleAuth(isSignUp: false),
                    icon: syncState.isLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.login),
                    label: Text(isEn ? 'Sign In' : 'Đăng nhập'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton.icon(
                    key: const Key('cloud_sign_up_button'),
                    onPressed: syncState.isLoading
                        ? null
                        : () => _handleAuth(isSignUp: true),
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                    label: Text(
                      isEn ? 'Create Account' : 'Đăng ký tài khoản mới',
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            SectionHeader(
              title: isEn
                  ? 'Two-Way PostgreSQL Sync'
                  : 'Đồng bộ 2 chiều với PostgreSQL',
            ),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: statusColor.withValues(alpha: 0.14),
                        foregroundColor: statusColor,
                        child: const Icon(Icons.verified_user_outlined),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              syncState.session!.email,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              'UID: ${syncState.session!.userId}',
                              style: theme.textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SwitchListTile(
                    key: const Key('cloud_auto_sync_switch'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      isEn
                          ? 'Auto-sync changes'
                          : 'Tự động đồng bộ khi sửa dữ liệu',
                    ),
                    subtitle: Text(
                      isEn
                          ? 'Automatically push updates after saving transactions'
                          : 'Tự động đẩy dữ liệu lên Supabase sau khi thêm/sửa/xóa giao dịch',
                    ),
                    value: syncState.autoSyncEnabled,
                    onChanged: (val) => ref
                        .read(cloudSyncProvider.notifier)
                        .setAutoSyncEnabled(val),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FilledButton.icon(
                    key: const Key('cloud_sync_now_button'),
                    onPressed: syncState.isSyncing ? null : _handleSync,
                    icon: syncState.isSyncing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sync),
                    label: Text(
                      syncState.isSyncing
                          ? (isEn ? 'Syncing...' : 'Đang đồng bộ...')
                          : (isEn
                                ? 'Sync Now (Push & Pull)'
                                : 'Đồng bộ ngay (Push & Pull)'),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton.icon(
                    key: const Key('cloud_sign_out_button'),
                    onPressed: syncState.isSyncing
                        ? null
                        : () => ref.read(cloudSyncProvider.notifier).signOut(),
                    icon: const Icon(Icons.logout),
                    label: Text(isEn ? 'Sign Out' : 'Đăng xuất'),
                  ),
                ],
              ),
            ),
            if (syncState.lastResult != null) ...[
              const SizedBox(height: AppSpacing.md),
              AppCard(
                key: const Key('cloud_last_sync_result_card'),
                borderSide: BorderSide(color: AppColors.incomeFor(context)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEn ? 'Latest Sync Summary' : 'Kết quả đồng bộ gần nhất',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(syncState.lastResult!.message),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        Chip(
                          label: Text(
                            '${isEn ? 'Pushed' : 'Đã đẩy lên'}: ${syncState.lastResult!.pushedCount}',
                            style: AppTheme.tabularStyle(
                              const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        Chip(
                          label: Text(
                            '${isEn ? 'Pulled' : 'Đã tải về'}: ${syncState.lastResult!.pulledCount}',
                            style: AppTheme.tabularStyle(
                              const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],

          const SizedBox(height: AppSpacing.lg),

          // 3. Giải thích cơ chế & bảng đồng bộ
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEn
                      ? 'Conflict Resolution & Tables'
                      : 'Cơ chế đồng bộ & 5 bảng PostgreSQL',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  isEn
                      ? '• Offline-first with Drift SQLite + Last-Write-Wins by updated_at.\n'
                            '• Synced tables: accounts, categories, recurring_rules, budgets, transactions.\n'
                            '• Soft-deleted records (deleted_at) and archived flags are preserved across devices.\n'
                            '• Run supabase/schema.sql in Supabase SQL Editor and enable Row Level Security.'
                      : '• Hoạt động Offline-first trên Drift SQLite, xử lý xung đột Last-Write-Wins theo updated_at.\n'
                            '• Đồng bộ đủ 5 bảng: accounts, categories, recurring_rules, budgets, transactions.\n'
                            '• Bảo toàn cả bản ghi xóa mềm (deleted_at) và lưu trữ (is_archived) giữa các máy.\n'
                            '• Chạy file supabase/schema.sql trong Supabase SQL Editor để tạo bảng & bật RLS.',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
