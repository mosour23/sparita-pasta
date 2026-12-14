import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_ordering_app/data/customer_session.dart';
import 'package:restaurant_ordering_app/data/supabase_config.dart';
import 'package:restaurant_ordering_app/screens/admin_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

User _user({required bool isAnonymous, String? email}) => User(
  id: 'user-1',
  appMetadata: const {},
  userMetadata: const {},
  aud: 'authenticated',
  createdAt: '2026-12-14T00:00:00Z',
  email: email,
  isAnonymous: isAnonymous,
);

void main() {
  group('CustomerSession', () {
    test('signs in anonymously when nobody is signed in', () async {
      var signedIn = false;
      var calls = 0;
      final session = CustomerSession(
        hasSession: () => signedIn,
        signInAnonymously: () async {
          calls++;
          signedIn = true;
        },
      );

      expect(await session.ensureSignedIn(), isTrue);
      expect(calls, 1);
      expect(session.lastError, isNull);
    });

    test('reuses a saved session instead of creating a new account', () async {
      var calls = 0;
      final session = CustomerSession(
        hasSession: () => true,
        signInAnonymously: () async => calls++,
      );

      expect(await session.ensureSignedIn(), isTrue);
      expect(calls, 0);
    });

    test('calls made during a sign-in share it', () async {
      final finish = Completer<void>();
      var calls = 0;
      final session = CustomerSession(
        hasSession: () => false,
        signInAnonymously: () {
          calls++;
          return finish.future;
        },
      );

      final first = session.ensureSignedIn();
      final second = session.ensureSignedIn();
      finish.complete();

      expect(await first, isTrue);
      expect(await second, isTrue);
      expect(calls, 1);
    });

    test('a failed sign-in is reported and tried again next time', () async {
      var calls = 0;
      final session = CustomerSession(
        hasSession: () => false,
        signInAnonymously: () {
          calls++;
          if (calls == 1) throw const AuthException('No internet');
          return Future.value();
        },
      );

      expect(await session.ensureSignedIn(), isFalse);
      expect(session.lastError, contains('No internet'));

      expect(await session.ensureSignedIn(), isTrue);
      expect(session.lastError, isNull);
      expect(calls, 2);
    });
  });

  test('demo mode never signs in', () async {
    expect(SupabaseConfig.isConfigured, isFalse);
    expect(await SupabaseConfig.ensureCustomerSignedIn(), isFalse);
    expect(SupabaseConfig.client, isNull);
    expect(SupabaseConfig.customerSignInError, isNull);
  });

  group('staffLoginUser', () {
    test('ignores anonymous customer sessions', () {
      expect(staffLoginUser(_user(isAnonymous: true)), isNull);
    });

    test('keeps email logins so their staff role is checked', () {
      final staff = _user(isAnonymous: false, email: 'staff@example.com');
      expect(staffLoginUser(staff), same(staff));
    });

    test('returns null when nobody is signed in', () {
      expect(staffLoginUser(null), isNull);
    });
  });
}
