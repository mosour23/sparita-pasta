/// Pure validation helpers shared by the checkout and reservation forms.
///
/// Each function returns an English message key (translated by the caller
/// through `context.l10n.text`) or `null` when the value is valid.
class FormValidators {
  FormValidators._();

  static const String requiredMessage = 'Required';
  static const String nameTooShortMessage = 'Enter at least 2 letters.';
  static const String invalidPhoneMessage =
      'Enter a Saudi mobile number like 05XXXXXXXX.';

  static const Map<String, String> _easternDigits = {
    '٠': '0',
    '١': '1',
    '٢': '2',
    '٣': '3',
    '٤': '4',
    '٥': '5',
    '٦': '6',
    '٧': '7',
    '٨': '8',
    '٩': '9',
  };

  static String? required(String? value) =>
      value == null || value.trim().isEmpty ? requiredMessage : null;

  static String? name(String? value) {
    final String? missing = required(value);
    if (missing != null) return missing;
    return value!.trim().length < 2 ? nameTooShortMessage : null;
  }

  /// Converts Arabic-Indic digits to Latin digits and removes spaces,
  /// dashes and brackets so `٠٥٥ ١٢٣ ٤٥٦٧` becomes `0551234567`.
  static String normalizePhone(String value) {
    final StringBuffer buffer = StringBuffer();
    for (final String char in value.trim().split('')) {
      buffer.write(_easternDigits[char] ?? char);
    }
    return buffer.toString().replaceAll(RegExp(r'[\s\-()]'), '');
  }

  /// Accepts Saudi mobile numbers: `05XXXXXXXX`, `5XXXXXXXX`,
  /// `+9665XXXXXXXX` or `009665XXXXXXXX`.
  static bool isSaudiMobile(String value) =>
      RegExp(r'^(?:\+966|00966|966|0)?5\d{8}$').hasMatch(normalizePhone(value));

  static String? saudiMobile(String? value) {
    final String? missing = required(value);
    if (missing != null) return missing;
    return isSaudiMobile(value!) ? null : invalidPhoneMessage;
  }
}
