import 'restaurant_info.dart';

/// The restaurant's page on a delivery app. The admin adds these in
/// Admin -> Contact & VAT; Home shows a button for each one that is on.
class DeliveryAppLink {
  const DeliveryAppLink({
    required this.name,
    required this.url,
    this.enabled = true,
  });

  static const int maxApps = 8;
  static const int maxNameLength = 40;

  final String name;
  final String url;
  final bool enabled;

  /// The link, when it is a full `https://` address.
  Uri? get uri => RestaurantInfo.httpsLink(url);

  /// Shown to customers: on, named, and with a working link.
  bool get isVisible => enabled && name.trim().isNotEmpty && uri != null;

  Map<String, dynamic> toMap() => {
    'name': name.trim(),
    'url': url.trim(),
    'enabled': enabled,
  };

  /// Reads the saved list, skipping anything that is not an app.
  static List<DeliveryAppLink> listFrom(Object? value) {
    if (value is! List) return const [];
    final apps = <DeliveryAppLink>[];
    for (final entry in value) {
      if (entry is! Map) continue;
      final name = entry['name']?.toString().trim() ?? '';
      final url = entry['url']?.toString().trim() ?? '';
      if (name.isEmpty || url.isEmpty) continue;
      apps.add(
        DeliveryAppLink(
          name: name,
          url: url,
          enabled: entry['enabled'] != false,
        ),
      );
      if (apps.length == maxApps) break;
    }
    return List.unmodifiable(apps);
  }
}
