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
  });

  String localizedName(bool arabic) {
    final name = arabic && (nameArabic?.trim().isNotEmpty ?? false)
        ? nameArabic!.trim()
        : nameKey.trim();
    return name.replaceAll(
      RegExp(r'\bAl-Nugra\b', caseSensitive: false),
      'Al-Nuqra',
    );
  }

  String localizedAddress(bool arabic) {
    final address = arabic && (addressArabic?.trim().isNotEmpty ?? false)
        ? addressArabic!.trim()
        : addressKey.trim();
    return address.replaceAll(
      RegExp(r'\bhail\b', caseSensitive: false),
      'Hail',
    );
  }

  String localizedOpeningHours(bool arabic) {
    final hours = arabic ? openingHoursArabic : openingHoursEnglish;
    return hours?.trim().isNotEmpty == true
        ? hours!.trim()
        : 'Open daily, 2:00 PM - 3:00 AM';
  }

  Uri get phoneUri =>
      Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'\s+'), ''));

  Uri whatsappUri({required bool arabic}) =>
      Uri.https('wa.me', '/$whatsappNumber', {
        'text': arabic
            ? 'مرحبًا، لدي استفسار بخصوص طلب.'
            : 'Hello, I have a question about an order.',
      });

  Uri get mapUri => Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': mapQuery,
  });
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
