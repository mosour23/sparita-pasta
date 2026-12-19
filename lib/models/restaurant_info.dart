import 'delivery_app_link.dart';
import 'order_offers.dart';

/// Restaurant-wide contact links, VAT registration number and offers. The admin
/// edits these in Admin -> Contact & VAT; when Supabase is connected they are
/// stored in the `restaurant_settings` table, so no rebuild is needed.
class RestaurantInfo {
  const RestaurantInfo({
    this.whatsappNumber = placeholderWhatsappNumber,
    this.instagramUrl = 'https://instagram.com/sparita_pasta/',
    this.snapchatUrl = 'https://snapchat.com/t/yRqUpvRM',
    this.tiktokUrl = '',
    this.vatNumber = '',
    this.offers = const OrderOffers(),
    this.deliveryApps = const [],
    this.deliveryAppsSupported = true,
  });

  factory RestaurantInfo.fromMap(Map<String, dynamic> map) => RestaurantInfo(
    whatsappNumber: map['whatsapp_number']?.toString() ?? '',
    instagramUrl: map['instagram_url']?.toString() ?? '',
    snapchatUrl: map['snapchat_url']?.toString() ?? '',
    tiktokUrl: map['tiktok_url']?.toString() ?? '',
    vatNumber: map['vat_number']?.toString() ?? '',
    // Before the 20261217 migration the row has no offer columns.
    offers: map.containsKey('free_item_offers')
        ? OrderOffers.fromMap(map)
        : OrderOffers.none,
    // Before the 20261217100000 migration the row has no delivery apps.
    deliveryApps: DeliveryAppLink.listFrom(map['delivery_apps']),
    deliveryAppsSupported: map.containsKey('delivery_apps'),
  );

  /// +966 50 000 0000, until the owner sets the real number.
  static const placeholderWhatsappNumber = '966500000000';

  /// Digits only, such as `966500000000`.
  final String whatsappNumber;
  final String instagramUrl;
  final String snapchatUrl;
  final String tiktokUrl;

  /// 15 digits starting and ending with 3, or empty when not set.
  final String vatNumber;

  /// Delivery fee, free delivery, free items and the meal card.
  final OrderOffers offers;

  /// The restaurant's pages on delivery apps, in the admin's order.
  final List<DeliveryAppLink> deliveryApps;

  /// False until the delivery apps migration has been run, so saving the
  /// contact settings does not ask for a column the database lacks.
  final bool deliveryAppsSupported;

  /// The apps Home shows a button for.
  List<DeliveryAppLink> get visibleDeliveryApps =>
      deliveryApps.where((app) => app.isVisible).toList();

  RestaurantInfo copyWith({OrderOffers? offers}) => RestaurantInfo(
    whatsappNumber: whatsappNumber,
    instagramUrl: instagramUrl,
    snapchatUrl: snapchatUrl,
    tiktokUrl: tiktokUrl,
    vatNumber: vatNumber,
    offers: offers ?? this.offers,
    deliveryApps: deliveryApps,
    deliveryAppsSupported: deliveryAppsSupported,
  );

  /// Contact fields and delivery apps; offers are saved with
  /// [OrderOffers.toMap].
  Map<String, dynamic> toMap() => {
    'whatsapp_number': whatsappNumber,
    'instagram_url': instagramUrl,
    'snapchat_url': snapchatUrl,
    'tiktok_url': tiktokUrl,
    'vat_number': vatNumber,
    if (deliveryAppsSupported)
      'delivery_apps': deliveryApps.map((app) => app.toMap()).toList(),
  };

  /// A `wa.me` chat link, or null when no number is set.
  Uri? whatsappUri({required bool arabic}) {
    if (!RegExp(r'^9665\d{8}$').hasMatch(whatsappNumber)) return null;
    return Uri.https('wa.me', '/$whatsappNumber', {
      'text': arabic
          ? 'مرحبًا، لدي استفسار عن مطعم سباريتا باستا.'
          : 'Hello, I have a question about Sparita Pasta.',
    });
  }

  Uri? get instagramUri => httpsLink(instagramUrl);
  Uri? get snapchatUri => httpsLink(snapchatUrl);
  Uri? get tiktokUri => httpsLink(tiktokUrl);

  /// Only full `https://` links are opened.
  static Uri? httpsLink(String value) {
    final Uri? uri = Uri.tryParse(value.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    return uri;
  }

  /// Turns a Saudi mobile typed as `05XXXXXXXX`, `+966 5X XXX XXXX` and so on
  /// into `9665XXXXXXXX`. Returns null when it is not a Saudi mobile number.
  static String? normalizeWhatsappNumber(String value) {
    final String digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    final Match? match = RegExp(
      r'^(?:00966|966|0)?(5\d{8})$',
    ).firstMatch(digits);
    return match == null ? null : '966${match.group(1)}';
  }

  /// Saudi VAT registration numbers: 15 digits, first and last digit 3.
  static bool isValidVatNumber(String value) =>
      RegExp(r'^3\d{13}3$').hasMatch(value);
}
