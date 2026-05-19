import 'package:card_passbook_scanner/parsers/name_extractor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('extractPersonName - card', () {
    test('extracts name near card number and expiry', () {
      final lines = '''
4111 1111 1111 1111
VALID THRU 12/25
JOHN MICHAEL DOE
VISA PLATINUM
'''
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();

      final name = extractPersonName(lines: lines, context: NameContext.card);
      expect(name, 'John Michael Doe');
    });

    test('extracts from CARD HOLDER label', () {
      final lines = ['CARD HOLDER', 'PRIYA SHARMA'].map((l) => l.trim()).toList();
      final name = extractPersonName(lines: lines, context: NameContext.card);
      expect(name, 'Priya Sharma');
    });

    test('fixes spaced embossed letters', () {
      final lines = ['J O H N   D O E'].map((l) => l.trim()).toList();
      final name = extractPersonName(lines: lines, context: NameContext.card);
      expect(name, 'John Doe');
    });

    test('skips VISA PLATINUM brand line', () {
      final lines = '''
4111111111111111
VISA PLATINUM
RAHUL KUMAR
'''
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();

      final name = extractPersonName(lines: lines, context: NameContext.card);
      expect(name, 'Rahul Kumar');
    });
  });

  group('extractPersonName - passbook', () {
    test('merges split name lines', () {
      final lines = '''
STATE BANK OF INDIA
NAME
RAHUL
KUMAR SHARMA
A/C NO 123456789
'''
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();

      final name = extractPersonName(
        lines: lines,
        context: NameContext.passbook,
      );
      expect(name, isNotNull);
      expect(name!.toUpperCase(), contains('RAHUL'));
      expect(name.toUpperCase(), contains('SHARMA'));
    });

    test('extracts from ACCOUNT HOLDER label', () {
      final lines = [
        'ACCOUNT HOLDER : NEHA GUPTA',
        'IFSC SBIN0001234',
      ];
      final name = extractPersonName(
        lines: lines,
        context: NameContext.passbook,
      );
      expect(name, 'Neha Gupta');
    });
  });
}
