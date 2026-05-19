import 'package:card_passbook_scanner/parsers/luhn.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isValidCard', () {
    test('returns true for valid Visa test number', () {
      expect(isValidCard('4111111111111111'), isTrue);
    });

    test('returns true with spaces and dashes', () {
      expect(isValidCard('4111 1111 1111 1111'), isTrue);
      expect(isValidCard('4111-1111-1111-1111'), isTrue);
    });

    test('returns false for invalid checksum', () {
      expect(isValidCard('4111111111111112'), isFalse);
    });

    test('returns false for too short numbers', () {
      expect(isValidCard('123456'), isFalse);
    });

    test('returns false for empty input', () {
      expect(isValidCard(''), isFalse);
    });

    test('returns true for valid Mastercard', () {
      expect(isValidCard('5555555555554444'), isTrue);
    });
  });
}
