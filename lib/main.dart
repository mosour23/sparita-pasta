import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'data/supabase_config.dart';
import 'screens/admin_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/checkout_screen.dart';
import 'screens/my_orders_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/rate_dishes_screen.dart';
import 'screens/reservation_screen.dart';
import 'screens/restaurant_tab_shell.dart';
import 'screens/search_screen.dart';
import 'theme/app_theme.dart';
import 'providers/cart_provider.dart';
import 'providers/catalog_provider.dart';
import 'providers/branch_provider.dart';
import 'providers/loyalty_provider.dart';
import 'providers/language_provider.dart';
import 'providers/restaurant_info_provider.dart';
import 'l10n/app_localizations.dart';
import 'utils/saudi_formatters.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseConfig.initializeIfConfigured();
  // Sign the customer in anonymously in the background so a slow network
  // never delays the app opening. Does nothing in demo mode.
  unawaited(SupabaseConfig.ensureCustomerSignedIn());
  runApp(const RestaurantApp());
}

class RestaurantApp extends StatelessWidget {
  const RestaurantApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => CatalogProvider()..load()),
        ChangeNotifierProvider(create: (_) => BranchProvider()..load()),
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
        ChangeNotifierProvider(create: (_) => RestaurantInfoProvider()..load()),
        // The meal card follows the admin's offer settings.
        ChangeNotifierProxyProvider<RestaurantInfoProvider, LoyaltyProvider>(
          create: (_) =>
              LoyaltyProvider(service: SupabaseConfig.loyaltyService)
                ..refresh(),
          update: (_, info, loyalty) {
            final offers = info.info.offers;
            return loyalty!..configureMealCard(
              enabled: offers.mealCardEnabled,
              mealsNeeded: offers.mealCardMeals,
            );
          },
        ),
      ],
      child: Builder(
        builder: (context) => MaterialApp(
          onGenerateTitle: (context) =>
              AppLocalizations.of(context).text('Sparita'),
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          locale: context.watch<LanguageProvider>().locale,
          supportedLocales: const [
            SaudiFormatters.englishSaudiLocale,
            SaudiFormatters.arabicSaudiLocale,
          ],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: const RestaurantTabShell(),
          routes: {
            '/cart': (_) => const CartScreen(),
            '/checkout': (_) => const CheckoutScreen(),
            '/profile': (_) => const ProfileScreen(),
            '/search': (_) => const SearchScreen(),
            '/reservation': (_) => const ReservationScreen(),
            '/admin': (_) => const AdminScreen(),
            '/rate-dishes': (_) => const RateDishesScreen(),
            '/my-orders': (_) => const MyOrdersScreen(),
          },
        ),
      ),
    );
  }
}
