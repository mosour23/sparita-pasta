import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'customer_orders_service.dart';
import 'customer_session.dart';
import 'loyalty_service.dart';
import 'order_service.dart';
import 'rating_service.dart';
import 'reservation_service.dart';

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

  /// Sends real orders to the restaurant, or null in demo mode.
  static OrderService? get orderService {
    final override = debugOrderServiceOverride;
    if (override != null) return override;
    final supabase = client;
    if (supabase == null) return null;
    return SupabaseOrderService(
      supabase,
      ensureSignedIn: ensureCustomerSignedIn,
    );
  }

  /// Lets tests check the connected checkout without a Supabase project.
  @visibleForTesting
  static OrderService? debugOrderServiceOverride;

  /// Sends real reservations to the restaurant, or null in demo mode.
  static ReservationService? get reservationService {
    final override = debugReservationServiceOverride;
    if (override != null) return override;
    final supabase = client;
    if (supabase == null) return null;
    return SupabaseReservationService(
      supabase,
      ensureSignedIn: ensureCustomerSignedIn,
    );
  }

  /// Lets tests check connected reservations without a Supabase project.
  @visibleForTesting
  static ReservationService? debugReservationServiceOverride;

  /// Reads real meal card stamps, or null in demo mode.
  static LoyaltyService? get loyaltyService {
    final override = debugLoyaltyServiceOverride;
    if (override != null) return override;
    final supabase = client;
    if (supabase == null) return null;
    return SupabaseLoyaltyService(
      supabase,
      ensureSignedIn: ensureCustomerSignedIn,
    );
  }

  /// Lets tests check connected meal card stamps without a Supabase project.
  @visibleForTesting
  static LoyaltyService? debugLoyaltyServiceOverride;

  /// Dish ratings: saved to the database when connected, kept on the phone
  /// in demo mode.
  static RatingService get ratingService {
    final override = debugRatingServiceOverride;
    if (override != null) return override;
    final supabase = client;
    if (supabase == null) return const DemoRatingService();
    return SupabaseRatingService(
      supabase,
      ensureSignedIn: ensureCustomerSignedIn,
    );
  }

  /// Lets tests check connected ratings without a Supabase project.
  @visibleForTesting
  static RatingService? debugRatingServiceOverride;

  /// The customer's own orders: from the database when connected, from
  /// this phone in demo mode.
  static CustomerOrdersService get customerOrdersService {
    final override = debugCustomerOrdersServiceOverride;
    if (override != null) return override;
    final supabase = client;
    if (supabase == null) return const DemoCustomerOrdersService();
    return SupabaseCustomerOrdersService(
      supabase,
      ensureSignedIn: ensureCustomerSignedIn,
    );
  }

  /// Lets tests check the order list without a Supabase project.
  @visibleForTesting
  static CustomerOrdersService? debugCustomerOrdersServiceOverride;

  /// Why the last customer sign-in failed, or null.
  static String? get customerSignInError => _customerSession?.lastError;
}
