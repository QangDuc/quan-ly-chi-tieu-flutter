import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

class AppLockState {
  final bool isEnabled;
  final bool isLocked;

  const AppLockState({this.isEnabled = false, this.isLocked = false});

  AppLockState copyWith({bool? isEnabled, bool? isLocked}) {
    return AppLockState(
      isEnabled: isEnabled ?? this.isEnabled,
      isLocked: isLocked ?? this.isLocked,
    );
  }
}

class AppLockService {
  final LocalAuthentication _localAuth;
  final Future<bool> Function()? overrideAuthenticator;

  AppLockService({LocalAuthentication? localAuth, this.overrideAuthenticator})
    : _localAuth = localAuth ?? LocalAuthentication();

  Future<bool> authenticateUser() async {
    if (overrideAuthenticator != null) {
      return overrideAuthenticator!();
    }
    try {
      if (kIsWeb) return true;
      final isSupported = await _localAuth.isDeviceSupported();
      if (!isSupported) {
        return true;
      }
      return await _localAuth.authenticate(
        localizedReason: 'Xác thực để mở khóa ứng dụng Quản lý chi tiêu',
        biometricOnly: false,
      );
    } catch (_) {
      return true;
    }
  }
}

final appLockServiceProvider = Provider<AppLockService>((ref) {
  return AppLockService();
});

class AppLockNotifier extends Notifier<AppLockState> {
  @override
  AppLockState build() => const AppLockState();

  void setEnabled(bool enabled) {
    state = state.copyWith(
      isEnabled: enabled,
      isLocked: enabled ? state.isLocked : false,
    );
  }

  void lockNow() {
    if (state.isEnabled) {
      state = state.copyWith(isLocked: true);
    }
  }

  Future<bool> unlock() async {
    final service = ref.read(appLockServiceProvider);
    final ok = await service.authenticateUser();
    if (ok) {
      state = state.copyWith(isLocked: false);
    }
    return ok;
  }
}

final appLockProvider = NotifierProvider<AppLockNotifier, AppLockState>(
  AppLockNotifier.new,
);
