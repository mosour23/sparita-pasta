import 'package:flutter/widgets.dart';

class SaudiFormatters {
  SaudiFormatters._();

  static const Locale englishSaudiLocale = Locale('en', 'SA');
  static const Locale arabicSaudiLocale = Locale('ar', 'SA');

  static String formatSar(double amount, {bool arabic = false}) {
    final String value = amount.toStringAsFixed(2);
    return arabic ? '$value ريال' : 'SAR $value';
  }

  static String formatSarSigned(double amount, {bool arabic = false}) {
    final String sign = amount < 0 ? '-' : '';
    final String value = amount.abs().toStringAsFixed(2);
    return arabic ? '$sign$value ريال' : '${sign}SAR $value';
  }
}
