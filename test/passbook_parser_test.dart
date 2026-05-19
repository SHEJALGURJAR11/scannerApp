import 'package:card_passbook_scanner/parsers/passbook_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parsePassbook', () {
    test('extracts account number, IFSC, and holder name', () {
      const raw = '''
STATE BANK OF INDIA
NAME : RAHUL KUMAR SHARMA
A/C NO : 123456789012
IFSC CODE : SBIN0001234
BRANCH : MUMBAI MAIN
''';

      final result = parsePassbook(raw);

      expect(result.accountHolderName, 'Rahul Kumar Sharma');
      expect(result.accountNumber, '123456789012');
      expect(result.ifscCode, 'SBIN0001234');
    });

    test('picks labeled account number among multiple numbers', () {
      const raw = '''
MICR : 400002015
ACCOUNT NUMBER : 987654321098
DATE : 15052024
IFSC : HDFC0000456
PRIYA PATEL
''';

      final result = parsePassbook(raw);

      expect(result.accountNumber, '987654321098');
      expect(result.ifscCode, 'HDFC0000456');
    });

    test('fixes OCR O in IFSC fifth character', () {
      const raw = 'IFSC SBIN0O01234\nA/C 112233445566';
      final result = parsePassbook(raw);

      expect(result.ifscCode, 'SBIN0001234');
      expect(result.accountNumber, '112233445566');
    });

    test('extracts spaced IFSC', () {
      const raw = '''
NAME : AMIT VERMA
IFSC CODE : SBIN 0001234
A/C NO : 556677889900
''';
      final result = parsePassbook(raw);

      expect(result.ifscCode, 'SBIN0001234');
      expect(result.accountHolderName, 'Amit Verma');
    });

    test('extracts IFSC on next line after label', () {
      const raw = '''
ACCOUNT HOLDER : NEHA GUPTA
IFSC CODE
ICIC0001234
A/C NO 998877665544
''';
      final result = parsePassbook(raw);

      expect(result.ifscCode, 'ICIC0001234');
      expect(result.accountHolderName, 'Neha Gupta');
    });

    test('extracts name from account holder label', () {
      const raw = 'ACCOUNT HOLDER : AMIT VERMA\nA/C NO 556677889900';
      final result = parsePassbook(raw);

      expect(result.accountHolderName, 'Amit Verma');
      expect(result.accountNumber, '556677889900');
    });

    test('skips bank name and picks holder name', () {
      const raw = '''
HDFC BANK LTD
MUMBAI BRANCH
SURESH KUMAR REDDY
A/C NO : 11223344556678
IFSC : HDFC0001234
''';
      final result = parsePassbook(raw);

      expect(result.accountHolderName, 'Suresh Kumar Reddy');
      expect(result.ifscCode, 'HDFC0001234');
    });

    test('extracts name on line after NAME label', () {
      const raw = '''
NAME
KAVYA SINGH
IFSC: UTIB0000123
A/C NO: 123456789
''';
      final result = parsePassbook(raw);

      expect(result.accountHolderName, 'Kavya Singh');
      expect(result.ifscCode, 'UTIB0000123');
    });

    test('returns error for empty text', () {
      final result = parsePassbook('   ');
      expect(result.hasAnyData, isFalse);
      expect(result.errorMessage, isNotNull);
    });
  });
}
