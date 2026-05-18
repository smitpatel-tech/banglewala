import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_service.dart';
import '../../../shared/models/profile_model.dart';

// ── State class ──────────────────────────────────────────────────────────────

sealed class AuthState {
  const AuthState();
}

class AuthLoading extends AuthState {
  const AuthLoading();
}

class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated();
}

class AuthAuthenticated extends AuthState {
  final User user;
  final ProfileModel profile;
  const AuthAuthenticated({required this.user, required this.profile});
}

class AuthError extends AuthState {
  final String message;
  const AuthError(this.message);
}

// ── Notifier ─────────────────────────────────────────────────────────────────

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    _listenToAuthChanges();
    // Check existing session on startup
    final user = SupabaseService.currentUser;
    if (user != null) {
      _loadProfile(user);
      return const AuthLoading();
    }
    return const AuthUnauthenticated();
  }

  void _listenToAuthChanges() {
    SupabaseService.authStateChanges.listen((supabaseAuthState) {
      final event = supabaseAuthState.event;
      final session = supabaseAuthState.session;

      if (event == AuthChangeEvent.signedIn && session != null) {
        _loadProfile(session.user);
      } else if (event == AuthChangeEvent.signedOut) {
        state = const AuthUnauthenticated();
      }
    });
  }

  Future<void> _loadProfile(User user) async {
    state = const AuthLoading();
    try {
      final data = await SupabaseService.fetchProfile(user.id);
      if (data == null) {
        state = AuthError('Profile not found. Contact your administrator.');
        return;
      }
      final profile = ProfileModel.fromMap(data);

      // Persist language pref locally
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('language_pref', profile.languagePref);

      state = AuthAuthenticated(user: user, profile: profile);
    } catch (e) {
      state = AuthError('Failed to load profile: $e');
    }
  }

  /// Sign in with email & password.
  Future<String?> signIn({
    required String email,
    required String password,
  }) async {
    state = const AuthLoading();
    try {
      await SupabaseService.signIn(email: email, password: password);
      // Auth state listener will fire and call _loadProfile
      return null; // null = success
    } on AuthException catch (e) {
      state = const AuthUnauthenticated();
      return e.message;
    } catch (e) {
      state = const AuthUnauthenticated();
      return 'An unexpected error occurred';
    }
  }

  /// Sign out current user.
  Future<void> signOut() async {
    await SupabaseService.signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('language_pref');
    state = const AuthUnauthenticated();
  }

  /// Toggle language and persist to DB + SharedPreferences.
  Future<void> toggleLanguage() async {
    final current = state;
    if (current is! AuthAuthenticated) return;

    final newLang =
        current.profile.languagePref == 'en' ? 'gu' : 'en';
    final updatedProfile = current.profile.copyWith(languagePref: newLang);
    state = AuthAuthenticated(user: current.user, profile: updatedProfile);

    // Persist
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language_pref', newLang);
    await SupabaseService.updateLanguagePref(current.user.id, newLang);
  }

  /// Get current profile or null.
  ProfileModel? get currentProfile {
    final s = state;
    return s is AuthAuthenticated ? s.profile : null;
  }
}

// ── Providers ────────────────────────────────────────────────────────────────

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

/// Convenient derived providers
final currentProfileProvider = Provider<ProfileModel?>((ref) {
  final authState = ref.watch(authProvider);
  return authState is AuthAuthenticated ? authState.profile : null;
});

final isOwnerProvider = Provider<bool>((ref) {
  final profile = ref.watch(currentProfileProvider);
  return profile?.isOwner ?? false;
});

/// Language as a Locale — driven by the profile's language_pref.
final appLocaleProvider = Provider<Locale>((ref) {
  final profile = ref.watch(currentProfileProvider);
  if (profile?.languagePref == 'gu') return const Locale('gu');
  return const Locale('en');
});
