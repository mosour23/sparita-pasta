import 'branch_hours.dart';

class RestaurantBranch {
  final String id;
  final String nameKey;
  final String addressKey;
  final String phone;
  final String whatsappNumber;
  final String mapQuery;
  final String? nameArabic;
  final String? addressArabic;
  final String? openingHoursEnglish;
  final String? openingHoursArabic;

  /// The hours this branch takes orders, or null to take them at any time.
  final WeeklyHours? weeklyHours;

  /// True while the owner has paused orders for this branch.
  final bool ordersPaused;

  const RestaurantBranch({
    required this.id,
    required this.nameKey,
    required this.addressKey,
    required this.phone,
    required this.whatsappNumber,
    required this.mapQuery,
    this.nameArabic,
    this.addressArabic,
    this.openingHoursEnglish,
    this.openingHoursArabic,
    this.weeklyHours,
    this.ordersPaused = false,
  });

  /// The same branch with new ordering hours.
  RestaurantBranch withOrderingHours({
    required WeeklyHours? weeklyHours,
    required bool ordersPaused,
  }) => RestaurantBranch(
    id: id,
    nameKey: nameKey,
    addressKey: addressKey,
    phone: phone,
    whatsappNumber: whatsappNumber,
    mapQuery: mapQuery,
    nameArabic: nameArabic,
    addressArabic: addressArabic,
    openingHoursEnglish: openingHoursEnglish,
    openingHoursArabic: openingHoursArabic,
    weeklyHours: weeklyHours,
    ordersPaused: ordersPaused,
  );

  /// Whether this branch takes orders at [moment].
  bool isTakingOrdersAt(DateTime moment) {
    if (ordersPaused) return false;
    return weeklyHours?.isOpenAt(moment) ?? true;
  }

  /// When a closed branch opens again (Saudi wall clock time), or null when
  /// orders are paused or no opening is set.
  DateTime? nextOpeningAfter(DateTime moment) =>
      ordersPaused ? null : weeklyHours?.nextOpening(moment);

  String localizedName(bool arabic) =>
      arabic && (nameArabic?.isNotEmpty ?? false) ? nameArabic! : nameKey;

  String localizedAddress(bool arabic) =>
      arabic && (addressArabic?.isNotEmpty ?? false)
      ? addressArabic!
      : addressKey;

  String localizedOpeningHours(bool arabic) =>
      (arabic ? openingHoursArabic : openingHoursEnglish) ??
      'Open daily, 2:00 PM - 3:00 AM';

  Uri get phoneUri =>
      Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'\s+'), ''));

  Uri whatsappUri({required bool arabic}) =>
      Uri.https('wa.me', '/$whatsappNumber', {
        'text': arabic
            ? 'مرحبًا، لدي استفسار بخصوص طلب.'
            : 'Hello, I have a question about an order.',
      });

  /// A Google Maps link pasted by the admin (such as
  /// `https://maps.app.goo.gl/...`) opens as is; any other text is searched.
  Uri get mapUri {
    final Uri? direct = Uri.tryParse(mapQuery.trim());
    if (direct != null && direct.scheme == 'https' && direct.host.isNotEmpty) {
      return direct;
    }
    return Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': mapQuery,
    });
  }
}

const restaurantBranches = <RestaurantBranch>[
  RestaurantBranch(
    id: 'al_nuqra',
    nameKey: 'Al-Nuqra Branch',
    addressKey: 'Fahd Al Ali Al Arifi, Al-Nuqra, Hail',
    phone: '054 771 6126',
    whatsappNumber: '966547716126',
    mapQuery: 'Fahd Al Ali Al Arifi, Al-Nuqra, Hail, Saudi Arabia',
  ),
  RestaurantBranch(
    id: 'al_suwaifla',
    nameKey: 'Al-Suwaifla Branch',
    addressKey: 'HP8H+3R3, Al-Suwaifla, Hail',
    phone: '050 913 1971',
    whatsappNumber: '966509131971',
    mapQuery: 'HP8H+3R3, Al-Suwaifla, Hail, Saudi Arabia',
  ),
];
