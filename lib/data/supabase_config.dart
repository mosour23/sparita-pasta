import 'package:supabase_flutter/supabase_flutter.dart';

import 'customer_session.dart';

class SupabaseConfig {
  SupabaseConfig._();

  static const url = String.fromEnvironment('SUPABASE_URL');
  static const publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  static bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;
  static bool _initialized = false;
  static String? initializationError;
  static CustomerSession? _customerSession;

  static SupabaseClient? get client =>
      _initialized ? Supabase.instance.client : null;

  static Future<void> initializeIfConfigured() async {
    if (!isConfigured) return;
    try {
      await Supabase.initialize(url: url, publishableKey: publishableKey);
      _initialized = true;
      final auth = Supabase.instance.client.auth;
      _customerSession = CustomerSession(
        hasSession: () => auth.currentSession != null,
        signInAnonymously: () => auth.signInAnonymously(),
      );
    } catch (error) {
      initializationError = error.toString();
    }
  }

  /// Signs this device in as an anonymous customer when Supabase is connected
  /// and nobody is signed in yet. Returns false in demo mode or if sign-in
  /// failed (for example, no internet); the menu still loads either way.
  static Future<bool> ensureCustomerSignedIn() =>
      _customerSession?.ensureSignedIn() ?? Future.value(false);

  /// Why the last customer sign-in failed, or null.
  static String? get customerSignInError => _customerSession?.lastError;
}
