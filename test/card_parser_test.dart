import 'package:card_passbook_scanner/parsers/card_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseCard', () {
    test('extracts card number, expiry, and holder from typical OCR text', () {
      const raw = '''
VISA
4111 1111 1111 1111
VALID THRU 12/25
JOHN DOE
''';

      final result = parseCard(raw);

      expect(result.cardNumber, '4111111111111111');
      expect(result.expiryDate, '12/25');
      expect(result.cardHolderName, 'John Doe');
      expect(result.isValid, isTrue);
    });

    test('handles expiry with dash format', () {
      const raw = '''
5555 5555 5555 4444
EXP 03-28
JANE SMITH
''';

      final result = parseCard(raw);

      expect(result.cardNumber, '5555555555554444');
      expect(result.expiryDate, '03/28');
    });

    test('corrects OCR O to 0 in card number', () {
      const raw = '4111 1111 1111 1110\nVALID THRU 06/26\nALEX BROWN';
      final result = parseCard(raw);

      expect(result.cardNumber, '4111111111111110');
      expect(result.cardHolderName, 'Alex Brown');
    });

    test('returns error when text is empty', () {
      final result = parseCard('');
      expect(result.hasAnyData, isFalse);
      expect(result.errorMessage, isNotNull);
    });

    test('masks invalid Luhn number with warning', () {
      const raw = '4999 9999 9999 9999\nEXP 01/30\nTEST USER';
      final result = parseCard(raw);

      expect(result.cardNumber, isNotNull);
      expect(result.isValid, isFalse);
      expect(result.errorMessage, contains('Luhn'));
    });
  });
}
