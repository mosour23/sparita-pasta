import 'package:flutter_test/flutter_test.dart';

import 'package:restaurant_ordering_app/utils/form_validators.dart';

void main() {
  group('FormValidators.saudiMobile', () {
    test('accepts common Saudi mobile formats', () {
      for (final number in [
        '0501234567',
        '050 123 4567',
        '050-123-4567',
        '501234567',
        '+966501234567',
        '00966501234567',
        '٠٥٠١٢٣٤٥٦٧',
      ]) {
        expect(FormValidators.saudiMobile(number), isNull, reason: number);
      }
    });

    test('rejects empty, short, landline and foreign numbers', () {
      expect(FormValidators.saudiMobile(''), FormValidators.requiredMessage);
      expect(FormValidators.saudiMobile('   '), FormValidators.requiredMessage);
      for (final number in [
        '05012345',
        '0112345678',
        '+14155550123',
        '05012345678',
        'abcdefghij',
      ]) {
        expect(
          FormValidators.saudiMobile(number),
          FormValidators.invalidPhoneMessage,
          reason: number,
        );
      }
    });

    test('normalizes Arabic digits and separators', () {
      expect(FormValidators.normalizePhone(' ٠٥٥ ١٢٣-٤٥٦٧ '), '0551234567');
    });
  });

  group('FormValidators.name', () {
    test('needs at least two characters', () {
      expect(FormValidators.name(null), FormValidators.requiredMessage);
      expect(FormValidators.name('A'), FormValidators.nameTooShortMessage);
      expect(FormValidators.name('Al'), isNull);
      expect(FormValidators.name('سارة'), isNull);
    });
  });
}
