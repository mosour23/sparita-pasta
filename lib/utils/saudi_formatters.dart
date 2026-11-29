import 'package:flutter/widgets.dart';

class SaudiFormatters {
  SaudiFormatters._();

  static const Locale englishSaudiLocale = Locale('en', 'SA');
  static const Locale arabicSaudiLocale = Locale('ar', 'SA');

  static String formatSar(
    double amount, {
    bool arabic = false,
    bool arabicNumerals = false,
  }) {
    final String value = _formatAmount(amount, arabicNumerals);
    return arabic ? '$value ريال' : 'SAR $value';
  }

  static String formatSarSigned(
    double amount, {
    bool arabic = false,
    bool arabicNumerals = false,
  }) {
    final String sign = amount < 0 ? '-' : '';
    final String value = _formatAmount(amount.abs(), arabicNumerals);
    return arabic ? '$sign$value ريال' : '${sign}SAR $value';
  }

  static String _formatAmount(double amount, bool arabicNumerals) {
    final String value = amount.toStringAsFixed(2);
    if (!arabicNumerals) return value;

    const digits = '٠١٢٣٤٥٦٧٨٩';
    return value.replaceAll('.', '٫').replaceAllMapped(RegExp(r'\d'), (match) {
      return digits[int.parse(match.group(0)!)];
    });
  }
}
