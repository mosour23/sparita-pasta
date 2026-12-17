/// Keeps every customer signed in to Supabase with an anonymous account.
///
/// Anonymous accounts need no email or password. Supabase saves the session on
/// the device, so the same customer account (and its orders, reservations and
/// meal card stamps) is reused every time the app opens. It can be upgraded to
/// a permanent account later without losing that history.
///
/// Only used when Supabase is configured. Demo mode never creates a session.
class CustomerSession {
  CustomerSession({
    required bool Function() hasSession,
    required Future<void> Function() signInAnonymously,
  }) : _hasSession = hasSession,
       _signInAnonymously = signInAnonymously;

  final bool Function() _hasSession;
  final Future<void> Function() _signInAnonymously;
  Future<bool>? _pending;

  /// The last sign-in error, or null after a successful sign-in.
  String? lastError;

  /// Makes sure someone is signed in on this device and returns whether that
  /// worked. Reuses a saved session (customer or staff) when there is one.
  /// Calls made while a sign-in is running share that sign-in. A failed
  /// sign-in is tried again on the next call.
  Future<bool> ensureSignedIn() {
    if (_hasSession()) return Future.value(true);
    final pending = _pending;
    if (pending != null) return pending;

    final attempt = _signIn();
    _pending = attempt;
    attempt.whenComplete(() {
      if (identical(_pending, attempt)) _pending = null;
    });
    return attempt;
  }

  Future<bool> _signIn() async {
    try {
      await _signInAnonymously();
      lastError = null;
      return true;
    } catch (error) {
      lastError = error.toString();
      return false;
    }
  }
}
