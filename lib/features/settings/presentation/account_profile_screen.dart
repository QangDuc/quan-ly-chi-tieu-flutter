import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/services/app_lock_service.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../cloud_sync/services/supabase_sync_service.dart';
import '../services/user_profile_service.dart';

enum _AccountAuthMode { signIn, signUp }

class AccountProfileScreen extends ConsumerStatefulWidget {
  const AccountProfileScreen({super.key});

  @override
  ConsumerState<AccountProfileScreen> createState() =>
      _AccountProfileScreenState();
}

class _AccountProfileScreenState extends ConsumerState<AccountProfileScreen> {
  _AccountAuthMode _authMode = _AccountAuthMode.signIn;
  final TextEditingController _signUpNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  bool _obscurePassword = true;
  String? _localAuthError;

  @override
  void dispose() {
    _signUpNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleAuthSubmit(bool isEn) async {
    FocusScope.of(context).unfocus();
    setState(() => _localAuthError = null);

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (_authMode == _AccountAuthMode.signUp) {
      if (password != _confirmPasswordController.text) {
        setState(() {
          _localAuthError = isEn
              ? 'Confirmation password does not match.'
              : 'Mật khẩu xác nhận không khớp.';
        });
        return;
      }
    }

    final notifier = ref.read(cloudSyncProvider.notifier);
    final ok = _authMode == _AccountAuthMode.signUp
        ? await notifier.signUp(email: email, password: password)
        : await notifier.signIn(email: email, password: password);

    if (ok && mounted) {
      if (_authMode == _AccountAuthMode.signUp) {
        final enteredName = _signUpNameController.text.trim();
        if (enteredName.isNotEmpty) {
          final currentProfile = ref.read(userProfileProvider);
          ref
              .read(userProfileProvider.notifier)
              .updateProfile(
                displayName: enteredName,
                bio: currentProfile.bio,
                avatarColor: currentProfile.avatarColor,
              );
        }
      }
      _passwordController.clear();
      _confirmPasswordController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _authMode == _AccountAuthMode.signUp
                ? (isEn
                      ? 'Account created and signed in.'
                      : 'Đã tạo tài khoản và đăng nhập thành công.')
                : (isEn ? 'Signed in successfully.' : 'Đăng nhập thành công.'),
          ),
        ),
      );
    }
  }

  Future<void> _showEditProfileDialog(
    BuildContext context,
    UserProfileState profile,
    bool isEn,
  ) async {
    final nameController = TextEditingController(text: profile.displayName);
    final bioController = TextEditingController(text: profile.bio);
    var selectedColor = profile.avatarColor;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isEn ? 'Edit Profile' : 'Chỉnh sửa hồ sơ'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  key: const Key('edit_profile_name_input'),
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: isEn ? 'Display Name' : 'Tên hiển thị',
                    hintText: isEn ? 'e.g. Quang Duc' : 'Ví dụ: Quang Đức',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('edit_profile_bio_input'),
                  controller: bioController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: isEn
                        ? 'Financial Goal / Note'
                        : 'Mục tiêu tài chính / Ghi chú',
                    hintText: isEn
                        ? 'e.g. Save 30% monthly income'
                        : 'Ví dụ: Tiết kiệm 30% thu nhập mỗi tháng',
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isEn ? 'Avatar Color' : 'Màu ảnh đại diện',
                  style: Theme.of(ctx).textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xxs,
                  runSpacing: AppSpacing.xxs,
                  children: AppColors.accountPalette.asMap().entries.map((
                    entry,
                  ) {
                    final colorVal = entry.value;
                    final isSelected = colorVal == selectedColor;
                    return Semantics(
                      button: true,
                      selected: isSelected,
                      label: isEn
                          ? 'Avatar color ${entry.key + 1}'
                          : 'Màu ảnh đại diện số ${entry.key + 1}',
                      child: InkWell(
                        key: Key('profile_color_${entry.key}'),
                        customBorder: const CircleBorder(),
                        onTap: () =>
                            setDialogState(() => selectedColor = colorVal),
                        child: SizedBox(
                          width: AppSpacing.minTouchTarget,
                          height: AppSpacing.minTouchTarget,
                          child: Center(
                            child: CircleAvatar(
                              radius: 16,
                              backgroundColor: Color(colorVal),
                              child: isSelected
                                  ? const Icon(
                                      Icons.check,
                                      size: 16,
                                      color: AppColors.onPrimary,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(isEn ? 'Cancel' : 'Hủy'),
            ),
            FilledButton(
              key: const Key('save_profile_button'),
              onPressed: () {
                ref
                    .read(userProfileProvider.notifier)
                    .updateProfile(
                      displayName: nameController.text,
                      bio: bioController.text,
                      avatarColor: selectedColor,
                    );
                Navigator.of(ctx).pop();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        isEn
                            ? 'Profile updated.'
                            : 'Đã cập nhật hồ sơ cá nhân.',
                      ),
                    ),
                  );
                }
              },
              child: Text(isEn ? 'Save' : 'Lưu'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showChangePasswordDialog(
    BuildContext context,
    bool isEn,
  ) async {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    String? dialogError;
    var submitting = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isEn ? 'Change Password' : 'Đổi mật khẩu'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  key: const Key('current_password_input'),
                  controller: currentController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: isEn ? 'Current Password' : 'Mật khẩu hiện tại',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('new_password_input'),
                  controller: newController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: isEn ? 'New Password' : 'Mật khẩu mới',
                    hintText: isEn
                        ? 'At least 6 characters'
                        : 'Ít nhất 6 ký tự',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('confirm_new_password_input'),
                  controller: confirmController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: isEn
                        ? 'Confirm New Password'
                        : 'Nhập lại mật khẩu mới',
                  ),
                ),
                if (dialogError != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    dialogError!,
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
              child: Text(isEn ? 'Cancel' : 'Hủy'),
            ),
            FilledButton(
              key: const Key('confirm_change_password_button'),
              onPressed: submitting
                  ? null
                  : () async {
                      final newPwd = newController.text;
                      if (newPwd.length < 6) {
                        setDialogState(
                          () => dialogError = isEn
                              ? 'New password must be at least 6 characters.'
                              : 'Mật khẩu mới phải có ít nhất 6 ký tự.',
                        );
                        return;
                      }
                      if (newPwd != confirmController.text) {
                        setDialogState(
                          () => dialogError = isEn
                              ? 'Confirmation password does not match.'
                              : 'Mật khẩu xác nhận không khớp.',
                        );
                        return;
                      }
                      setDialogState(() {
                        submitting = true;
                        dialogError = null;
                      });
                      final ok = await ref
                          .read(cloudSyncProvider.notifier)
                          .changePassword(
                            currentPassword: currentController.text,
                            newPassword: newPwd,
                          );
                      if (!ctx.mounted) return;
                      if (ok) {
                        Navigator.of(ctx).pop();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isEn
                                    ? 'Password changed successfully.'
                                    : 'Đã đổi mật khẩu thành công.',
                              ),
                            ),
                          );
                        }
                      } else {
                        final err = ref.read(cloudSyncProvider).errorMessage;
                        setDialogState(() {
                          submitting = false;
                          dialogError =
                              err ??
                              (isEn
                                  ? 'Unable to change password.'
                                  : 'Không thể đổi mật khẩu.');
                        });
                      }
                    },
              child: Text(isEn ? 'Update' : 'Cập nhật'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showForgotPasswordDialog(
    BuildContext context,
    bool isEn,
  ) async {
    final resetEmailController = TextEditingController(
      text: _emailController.text.trim(),
    );
    String? dialogError;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isEn ? 'Reset Password' : 'Khôi phục mật khẩu'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEn
                      ? 'Enter your account email to receive password reset instructions.'
                      : 'Nhập email tài khoản để nhận hướng dẫn đặt lại mật khẩu.',
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('forgot_password_email_input'),
                  controller: resetEmailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    hintText: 'sinhvien@example.com',
                  ),
                ),
                if (dialogError != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    dialogError!,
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
              key: const Key('confirm_forgot_password_button'),
              onPressed: () async {
                final msg = await ref
                    .read(cloudSyncProvider.notifier)
                    .requestPasswordReset(email: resetEmailController.text);
                if (!ctx.mounted) return;
                if (msg != null) {
                  Navigator.of(ctx).pop();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(msg)));
                  }
                } else {
                  setDialogState(
                    () => dialogError =
                        ref.read(cloudSyncProvider).errorMessage ??
                        (isEn
                            ? 'Invalid email address.'
                            : 'Email không hợp lệ.'),
                  );
                }
              },
              child: Text(isEn ? 'Send Request' : 'Gửi yêu cầu'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showSignOutDialog(BuildContext context, bool isEn) async {
    var resetLocalProfile = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isEn ? 'Sign Out' : 'Đăng xuất tài khoản'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEn
                      ? 'Your local transactions on this device remain safe in SQLite.'
                      : 'Dữ liệu thu chi trên máy vẫn được giữ nguyên an toàn trong SQLite.',
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  key: const Key('sign_out_reset_profile_checkbox'),
                  contentPadding: EdgeInsets.zero,
                  value: resetLocalProfile,
                  onChanged: (val) =>
                      setDialogState(() => resetLocalProfile = val ?? false),
                  title: Text(
                    isEn
                        ? 'Also clear local display name & goal'
                        : 'Đặt lại tên hiển thị & ghi chú cục bộ',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(isEn ? 'Cancel' : 'Hủy'),
            ),
            FilledButton(
              key: const Key('confirm_sign_out_button'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.expenseFor(ctx),
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(isEn ? 'Sign Out' : 'Đăng xuất'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      await ref.read(cloudSyncProvider.notifier).signOut();
      if (resetLocalProfile) {
        ref.read(userProfileProvider.notifier).resetProfile();
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isEn ? 'Signed out successfully.' : 'Đã đăng xuất tài khoản.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(appLocaleProvider);
    final isEn = AppStrings.isEnglish(locale);
    final profile = ref.watch(userProfileProvider);
    final syncState = ref.watch(cloudSyncProvider);
    final lockState = ref.watch(appLockProvider);

    final accountsAsync = ref.watch(activeAccountsStreamProvider);
    final transactionsAsync = ref.watch(activeTransactionsStreamProvider);
    final categoriesAsync = ref.watch(activeCategoriesStreamProvider);

    final walletCount = accountsAsync.value?.length ?? 0;
    final txCount = transactionsAsync.value?.length ?? 0;
    final categoryCount = categoriesAsync.value?.length ?? 0;

    final displayName = profile.displayName.isNotEmpty
        ? profile.displayName
        : (syncState.isAuthenticated
              ? syncState.session!.email.split('@').first
              : AppStrings.guestAccountLabel(locale));
    final initials = UserProfileState.initialsFor(
      displayName: profile.displayName,
      email: syncState.session?.email,
    );
    final avatarColor = Color(profile.avatarColor);
    final theme = Theme.of(context);
    final effectiveError = _localAuthError ?? syncState.errorMessage;

    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.accountManagementTitle(locale))),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          // 1. Thẻ Hồ sơ tài khoản Hero
          HeroBalanceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      key: const Key('profile_avatar_circle'),
                      radius: 28,
                      backgroundColor: avatarColor,
                      foregroundColor: AppColors.onPrimary,
                      child: Text(
                        initials,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            key: const Key('profile_display_name_text'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: AppColors.onBalanceCard,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            syncState.isAuthenticated
                                ? syncState.session!.email
                                : (isEn
                                      ? 'Offline Local Mode'
                                      : 'Tài khoản cục bộ (Offline)'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.onBalanceCardMuted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (profile.bio.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    profile.bio,
                    key: const Key('profile_bio_text'),
                    style: const TextStyle(
                      color: AppColors.onBalanceCardMuted,
                      fontSize: 13,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.onBalanceCardOverlay,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        syncState.isAuthenticated
                            ? (syncState.useDemoBackend
                                  ? 'Supabase Demo Cloud'
                                  : 'Supabase Cloud')
                            : (isEn ? 'Guest Mode' : 'Chế độ Khách'),
                        style: const TextStyle(
                          color: AppColors.onBalanceCard,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (syncState.isAuthenticated)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.onBalanceCardOverlay,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'UID: ${syncState.session!.userId}',
                          style: AppTheme.tabularStyle(
                            const TextStyle(
                              color: AppColors.onBalanceCard,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    FilledButton.tonalIcon(
                      key: const Key('edit_profile_button'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.onBalanceCardOverlay,
                        foregroundColor: AppColors.onBalanceCard,
                        minimumSize: const Size(0, AppSpacing.minTouchTarget),
                      ),
                      onPressed: () =>
                          _showEditProfileDialog(context, profile, isEn),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(AppStrings.editProfileLabel(locale)),
                    ),
                    if (syncState.isAuthenticated)
                      FilledButton.tonalIcon(
                        key: const Key('profile_open_cloud_sync_button'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.onBalanceCardOverlay,
                          foregroundColor: AppColors.onBalanceCard,
                          minimumSize: const Size(0, AppSpacing.minTouchTarget),
                        ),
                        onPressed: () => context.push('/cloud-sync'),
                        icon: const Icon(Icons.cloud_sync_outlined, size: 18),
                        label: Text(isEn ? 'Cloud Sync' : 'Đồng bộ Cloud'),
                      ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.lg),

          // 2. Thống kê nhanh của chủ tài khoản
          SectionHeader(title: AppStrings.accountStatsTitle(locale)),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Row(
              children: [
                Expanded(
                  child: _ProfileStatItem(
                    label: isEn ? 'Wallets' : 'Ví tiền',
                    value: '$walletCount',
                  ),
                ),
                Expanded(
                  child: _ProfileStatItem(
                    label: isEn ? 'Transactions' : 'Giao dịch',
                    value: '$txCount',
                  ),
                ),
                Expanded(
                  child: _ProfileStatItem(
                    label: isEn ? 'Categories' : 'Danh mục',
                    value: '$categoryCount',
                  ),
                ),
              ],
            ),
          ),

          if (effectiveError != null) ...[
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
                      effectiveError,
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

          // 3. Xác thực tài khoản (khi chưa đăng nhập) hoặc Bảo mật & Mật khẩu (khi đã đăng nhập)
          if (!syncState.isAuthenticated) ...[
            SectionHeader(
              title: isEn
                  ? 'Sign In / Create Account'
                  : 'Đăng nhập / Đăng ký tài khoản',
            ),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<_AccountAuthMode>(
                    key: const Key('account_auth_mode_segmented'),
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: _AccountAuthMode.signIn,
                        label: Text(
                          isEn ? 'Sign In' : 'Đăng nhập',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ButtonSegment(
                        value: _AccountAuthMode.signUp,
                        label: Text(
                          isEn ? 'Sign Up' : 'Đăng ký',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    selected: {_authMode},
                    onSelectionChanged: (sel) {
                      setState(() {
                        _authMode = sel.first;
                        _localAuthError = null;
                      });
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (_authMode == _AccountAuthMode.signUp) ...[
                    TextField(
                      key: const Key('profile_signup_name_input'),
                      controller: _signUpNameController,
                      decoration: InputDecoration(
                        labelText: isEn ? 'Display Name' : 'Tên hiển thị',
                        hintText: isEn ? 'e.g. Quang Duc' : 'Ví dụ: Quang Đức',
                        prefixIcon: const Icon(Icons.person_outline),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  TextField(
                    key: const Key('profile_email_input'),
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      hintText: 'sinhvien@example.com',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    key: const Key('profile_password_input'),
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
                  if (_authMode == _AccountAuthMode.signUp) ...[
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      key: const Key('profile_confirm_password_input'),
                      controller: _confirmPasswordController,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: isEn
                            ? 'Confirm Password'
                            : 'Nhập lại mật khẩu',
                        prefixIcon: const Icon(Icons.lock_reset_outlined),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    key: const Key('profile_auth_submit_button'),
                    onPressed: syncState.isLoading
                        ? null
                        : () => _handleAuthSubmit(isEn),
                    icon: syncState.isLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            _authMode == _AccountAuthMode.signUp
                                ? Icons.person_add_alt_1_outlined
                                : Icons.login,
                          ),
                    label: Text(
                      _authMode == _AccountAuthMode.signUp
                          ? (isEn ? 'Create Account' : 'Tạo tài khoản mới')
                          : (isEn ? 'Sign In' : 'Đăng nhập'),
                    ),
                  ),
                  if (_authMode == _AccountAuthMode.signIn) ...[
                    const SizedBox(height: AppSpacing.xxs),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        key: const Key('profile_forgot_password_button'),
                        onPressed: () =>
                            _showForgotPasswordDialog(context, isEn),
                        child: Text(AppStrings.forgotPasswordLabel(locale)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ] else ...[
            SectionHeader(
              title: isEn ? 'Account & Security' : 'Bảo mật & Phiên đăng nhập',
            ),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    key: const Key('open_change_password_tile'),
                    leading: CircleAvatar(
                      backgroundColor: AppColors.infoFor(context)
                          .withValues(alpha: 0.14),
                      foregroundColor: AppColors.infoFor(context),
                      child: const Icon(Icons.password_outlined),
                    ),
                    title: Text(
                      AppStrings.changePasswordLabel(locale),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      isEn
                          ? 'Update your Supabase Auth password'
                          : 'Cập nhật mật khẩu tài khoản đăng nhập',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _showChangePasswordDialog(context, isEn),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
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
                    onChanged: (val) =>
                        ref.read(appLockProvider.notifier).setEnabled(val),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.incomeFor(context)
                          .withValues(alpha: 0.14),
                      foregroundColor: AppColors.incomeFor(context),
                      child: const Icon(Icons.cloud_done_outlined),
                    ),
                    title: Text(
                      AppStrings.cloudSyncTitle(locale),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      isEn
                          ? 'Configure server & push/pull 5 tables'
                          : 'Cấu hình máy chủ & đồng bộ 2 chiều 5 bảng',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/cloud-sync'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              key: const Key('profile_sign_out_button'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.expenseFor(context),
                side: BorderSide(color: AppColors.expenseFor(context)),
              ),
              onPressed: () => _showSignOutDialog(context, isEn),
              icon: const Icon(Icons.logout),
              label: Text(isEn ? 'Sign Out' : 'Đăng xuất tài khoản'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProfileStatItem extends StatelessWidget {
  final String label;
  final String value;

  const _ProfileStatItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: AppTheme.tabularStyle(theme.textTheme.titleLarge).copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
