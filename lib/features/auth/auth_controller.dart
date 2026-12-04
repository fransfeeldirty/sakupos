import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/auth_repository.dart';

const int kMaxFailedPinAttempts = 5;
const Duration kPinLockoutDuration = Duration(seconds: 30);

class ActiveSession {
  const ActiveSession({
    required this.userId,
    required this.name,
    required this.role,
  });

  final int userId;
  final String name;
  final String role; // 'staff' | 'admin'

  bool get isAdmin => role == 'admin';
  String get roleLabel => isAdmin ? 'System Admin' : 'Staff';
}

class AuthState {
  const AuthState({
    this.session,
    this.failedAttempts = 0,
    this.remainingLockSeconds = 0,
    this.errorMessage,
    this.isVerifying = false,
  });

  final ActiveSession? session;
  final int failedAttempts;
  final int remainingLockSeconds;
  final String? errorMessage;
  final bool isVerifying;

  bool get isAuthenticated => session != null;
  bool get isLockedOut => remainingLockSeconds > 0;

  AuthState copyWith({
    ActiveSession? session,
    bool clearSession = false,
    int? failedAttempts,
    int? remainingLockSeconds,
    String? errorMessage,
    bool clearError = false,
    bool? isVerifying,
  }) {
    return AuthState(
      session: clearSession ? null : (session ?? this.session),
      failedAttempts: failedAttempts ?? this.failedAttempts,
      remainingLockSeconds: remainingLockSeconds ?? this.remainingLockSeconds,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isVerifying: isVerifying ?? this.isVerifying,
    );
  }
}

class AuthController extends Notifier<AuthState> {
  Timer? _cooldownTimer;

  @override
  AuthState build() {
    ref.onDispose(() {
      _cooldownTimer?.cancel();
    });
    return const AuthState();
  }

  Future<bool> loginWithPin(String pin) async {
    if (state.isLockedOut || state.isVerifying) return false;

    state = state.copyWith(isVerifying: true, clearError: true);

    final repo = ref.read(authRepositoryProvider);
    final user = await repo.verifyPinLogin(pin);

    if (user != null) {
      _cooldownTimer?.cancel();
      state = AuthState(
        session: ActiveSession(
          userId: user.id,
          name: user.name,
          role: user.role,
        ),
        failedAttempts: 0,
        remainingLockSeconds: 0,
        isVerifying: false,
      );
      return true;
    }

    final nextFailed = state.failedAttempts + 1;
    if (nextFailed >= kMaxFailedPinAttempts) {
      _startLockout();
      return false;
    }

    state = state.copyWith(
      failedAttempts: nextFailed,
      isVerifying: false,
      errorMessage: 'PIN salah. Periksa kembali 6 digit PIN Anda.',
    );
    return false;
  }

  void _startLockout() {
    _cooldownTimer?.cancel();
    var secondsLeft = kPinLockoutDuration.inSeconds;

    state = state.copyWith(
      failedAttempts: kMaxFailedPinAttempts,
      remainingLockSeconds: secondsLeft,
      isVerifying: false,
      errorMessage: 'Terlalu banyak percobaan salah. Numpad dikunci sementara.',
    );

    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      secondsLeft--;
      if (secondsLeft <= 0) {
        timer.cancel();
        state = state.copyWith(
          failedAttempts: 0,
          remainingLockSeconds: 0,
          clearError: true,
        );
      } else {
        state = state.copyWith(remainingLockSeconds: secondsLeft);
      }
    });
  }

  void clearError() {
    if (state.errorMessage != null && !state.isLockedOut) {
      state = state.copyWith(clearError: true);
    }
  }

  void logout() {
    _cooldownTimer?.cancel();
    state = const AuthState();
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);
