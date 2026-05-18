import 'package:supabase_flutter/supabase_flutter.dart';
import '../constants/supabase_constants.dart';

/// Thin wrapper around the Supabase client.
/// Access via [SupabaseService.client] anywhere.
class SupabaseService {
  SupabaseService._();

  static SupabaseClient get client => Supabase.instance.client;

  static Future<void> initialize() async {
    await Supabase.initialize(
      url: SupabaseConstants.supabaseUrl,
      anonKey: SupabaseConstants.supabaseAnonKey,
    );
  }

  // ── Auth helpers ──────────────────────────────────────────────────────────

  static User? get currentUser => client.auth.currentUser;
  static bool get isLoggedIn => currentUser != null;
  static Stream<AuthState> get authStateChanges =>
      client.auth.onAuthStateChange;

  static Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) =>
      client.auth.signInWithPassword(email: email, password: password);

  static Future<void> signOut() => client.auth.signOut();

  // ── Profile helpers ───────────────────────────────────────────────────────

  static Future<Map<String, dynamic>?> fetchProfile(String userId) async {
    final data = await client
        .from(SupabaseConstants.profilesTable)
        .select()
        .eq('id', userId)
        .maybeSingle();
    return data;
  }

  static Future<void> updateLanguagePref(
      String userId, String langCode) async {
    await client
        .from(SupabaseConstants.profilesTable)
        .update({'language_pref': langCode}).eq('id', userId);
  }
}
