import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/supabase_config.dart';
import '../models/branch_hours.dart';
import '../models/restaurant_branch.dart';

class BranchProvider extends ChangeNotifier {
  List<RestaurantBranch> _branches = restaurantBranches;
  Object? _loadError;

  List<RestaurantBranch> get branches => List.unmodifiable(_branches);
  Object? get loadError => _loadError;

  Future<void> load() async {
    final client = SupabaseConfig.client;
    if (client == null) return;
    try {
      const basic =
          'id,name_en,name_ar,address_en,address_ar,phone,whatsapp_number,map_query,opening_hours_en,opening_hours_ar';
      List rows;
      try {
        // Ordering hours arrive with the 20261219120000 migration.
        rows = await client
            .from('branches')
            .select('$basic,weekly_hours,orders_paused')
            .eq('is_active', true)
            .order('name_en');
      } on PostgrestException {
        rows = await client
            .from('branches')
            .select(basic)
            .eq('is_active', true)
            .order('name_en');
      }
      _branches = rows
          .map((row) => _branchFromRow(Map<String, dynamic>.from(row as Map)))
          .toList();
      _loadError = null;
    } catch (error) {
      _branches = restaurantBranches;
      _loadError = error;
    }
    notifyListeners();
  }

  RestaurantBranch _branchFromRow(Map<String, dynamic> row) => RestaurantBranch(
    id: row['id'].toString(),
    nameKey: row['name_en']?.toString() ?? '',
    nameArabic: row['name_ar']?.toString(),
    addressKey: row['address_en']?.toString() ?? '',
    addressArabic: row['address_ar']?.toString(),
    phone: row['phone']?.toString() ?? '',
    whatsappNumber: row['whatsapp_number']?.toString() ?? '',
    mapQuery: row['map_query']?.toString() ?? '',
    openingHoursEnglish: row['opening_hours_en']?.toString(),
    openingHoursArabic: row['opening_hours_ar']?.toString(),
    weeklyHours: WeeklyHours.fromJson(row['weekly_hours']),
    ordersPaused: row['orders_paused'] == true,
  );

  /// Admin changes (such as ordering hours) in demo mode, where there is no
  /// database to load them from.
  void replaceBranch(RestaurantBranch branch) {
    _branches = [
      for (final existing in _branches)
        existing.id == branch.id ? branch : existing,
    ];
    notifyListeners();
  }
}
