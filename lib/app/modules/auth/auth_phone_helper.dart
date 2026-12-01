import 'package:intl_phone_field/phone_number.dart';
import 'package:intl_phone_field/countries.dart';

/// Shared phone parsing and validation for the phone entry widgets and their
/// submit handlers. The server receives a national number and numeric dial
/// code, matching the existing auth payload shape for any selected country.
class AuthPhoneHelper {
  AuthPhoneHelper._();

  static PhoneNumber? parseNationalNumber({
    required String? number,
    required String? countryCode,
    required String countryIsoCode,
  }) {
    final national = (number ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    final country = _country(countryIsoCode);
    final dialCode = (countryCode ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (country == null ||
        national.isEmpty ||
        (dialCode != country.dialCode && dialCode != country.fullCountryCode)) {
      return null;
    }

    if (national.length < country.minLength ||
        national.length > country.maxLength) {
      return null;
    }

    return PhoneNumber(
      countryISOCode: country.code,
      countryCode: '+${country.fullCountryCode}',
      number: national,
    );
  }

  static bool isValidCompleteNumber(
    String? completeNumber, {
    required String countryIsoCode,
  }) {
    final country = _country(countryIsoCode);
    if (country == null) return false;
    final digits = (completeNumber ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (!digits.startsWith(country.fullCountryCode)) return false;
    final national = digits.substring(country.fullCountryCode.length);
    return national.length >= country.minLength &&
        national.length <= country.maxLength;
  }

  static Country? _country(String? isoCode) {
    if (isoCode == null || isoCode.isEmpty) return null;
    for (final country in countries) {
      if (country.code.toUpperCase() == isoCode.toUpperCase()) return country;
    }
    return null;
  }
}
