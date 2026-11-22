import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'data/supabase_config.dart';
import 'screens/admin_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/checkout_screen.dart';
import 'screens/home_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/reservation_screen.dart';
import 'screens/search_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/brand_launch_splash.dart';
import 'providers/cart_provider.dart';
import 'providers/catalog_provider.dart';
import 'providers/branch_provider.dart';
import 'providers/loyalty_provider.dart';
import 'providers/language_provider.dart';
import 'l10n/app_localizations.dart';
import 'utils/saudi_formatters.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseConfig.initializeIfConfigured();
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
        ChangeNotifierProvider(create: (_) => LoyaltyProvider()),
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
      ],
      child: Builder(
        builder: (context) => MaterialApp(
          onGenerateTitle: (context) =>
              AppLocalizations.of(context).text('Restaurant Ordering App'),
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
          home: const _LaunchExperience(),
          routes: {
            '/cart': (_) => const CartScreen(),
            '/checkout': (_) => const CheckoutScreen(),
            '/profile': (_) => const ProfileScreen(),
            '/reservation': (_) => const ReservationScreen(),
            '/search': (_) => const SearchScreen(),
            '/admin': (_) => const AdminScreen(),
          },
        ),
      ),
    );
  }
}

class _LaunchExperience extends StatefulWidget {
  const _LaunchExperience();

  @override
  State<_LaunchExperience> createState() => _LaunchExperienceState();
}

class _LaunchExperienceState extends State<_LaunchExperience> {
  bool _showHome = false;

  void _finishIntro() {
    if (mounted && !_showHome) setState(() => _showHome = true);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: MediaQuery.of(context).disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 360),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) =>
          FadeTransition(opacity: animation, child: child),
      child: _showHome
          ? const HomeScreen(key: ValueKey('restaurant-home'))
          : BrandLaunchSplash(
              key: const ValueKey('brand-launch'),
              onFinished: _finishIntro,
            ),
    );
  }
}
