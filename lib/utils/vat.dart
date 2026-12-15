/// Saudi VAT. Menu prices already include it, as Saudi rules require for
/// prices shown to customers, so the VAT is the part of a total that is tax.
///
/// The database works out the same numbers for each order (see
/// `supabase/migrations/20261215000000_vat_and_restaurant_settings.sql`).
class VatBreakdown {
  const VatBreakdown._({
    required this.totalInclVat,
    required this.vat,
    required this.ratePercent,
  });

  /// Splits [total], which includes VAT, into the price before VAT and the
  /// VAT, rounded to the halala.
  factory VatBreakdown.fromInclusiveTotal(
    double total, {
    int ratePercent = saudiVatRatePercent,
  }) {
    final int totalHalalas = (total * 100).round();
    final int vatHalalas = (totalHalalas * ratePercent / (100 + ratePercent))
        .round();
    return VatBreakdown._(
      totalInclVat: totalHalalas / 100,
      vat: vatHalalas / 100,
      ratePercent: ratePercent,
    );
  }

  static const int saudiVatRatePercent = 15;

  final double totalInclVat;
  final double vat;
  final int ratePercent;

  double get totalExclVat => ((totalInclVat - vat) * 100).round() / 100;
}
