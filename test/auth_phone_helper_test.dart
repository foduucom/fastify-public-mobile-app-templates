import 'package:flutter_test/flutter_test.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_phone_helper.dart';

void main() {
  group('AuthPhoneHelper', () {
    test('normalizes formatted international input for the API payload', () {
      final phone = AuthPhoneHelper.parseNationalNumber(
        number: '(98765) 43210',
        countryCode: '+91',
        countryIsoCode: 'IN',
      );

      expect(phone, isNotNull);
      expect(phone!.number, '9876543210');
      expect(phone.countryCode, '+91');
    });

    test('accepts valid phone numbers outside the default country', () {
      final phone = AuthPhoneHelper.parseNationalNumber(
        number: '12345678',
        countryCode: '+852',
        countryIsoCode: 'HK',
      );

      expect(phone, isNotNull);
      expect(phone!.countryCode, '+852');
    });

    test('accepts a UK number using the selected dialing code', () {
      final phone = AuthPhoneHelper.parseNationalNumber(
        number: '7891234567',
        countryCode: '+44',
        countryIsoCode: 'GB',
      );

      expect(phone, isNotNull);
      expect(phone!.number, '7891234567');
    });

    test('rejects empty and too-short phone numbers', () {
      expect(
        AuthPhoneHelper.parseNationalNumber(
          number: '',
          countryCode: '+91',
          countryIsoCode: 'IN',
        ),
        isNull,
      );
      expect(
        AuthPhoneHelper.parseNationalNumber(
          number: '123',
          countryCode: '+91',
          countryIsoCode: 'IN',
        ),
        isNull,
      );
      expect(
        AuthPhoneHelper.isValidCompleteNumber('', countryIsoCode: 'IN'),
        isFalse,
      );
    });
  });
}
