import '../models/card_details.dart';
import 'luhn.dart';
import 'name_extractor.dart';

/// Parses raw OCR text from a payment card into structured [CardDetails].
CardDetails parseCard(String rawText) {
  if (rawText.trim().isEmpty) {
    return const CardDetails(errorMessage: 'No text detected from scan.');
  }

  final normalized = _normalizeOcrText(rawText);
  final lines = normalized
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();

  final cardNumber = _extractCardNumber(normalized, lines);
  final expiryDate = _extractExpiry(normalized, lines);
  final cardHolderName = extractPersonName(
    lines: lines,
    context: NameContext.card,
    excludeContains: cardNumber,
  );

  if (cardNumber == null && expiryDate == null && cardHolderName == null) {
    return const CardDetails(
      errorMessage: 'Could not extract card details. Try a clearer scan.',
    );
  }

  final valid = cardNumber != null && isValidCard(cardNumber);

  return CardDetails(
    cardNumber: cardNumber,
    expiryDate: expiryDate,
    cardHolderName: cardHolderName,
    isValid: valid,
    errorMessage: cardNumber != null && !valid
        ? 'Card number failed Luhn validation.'
        : null,
  );
}

String _normalizeOcrText(String text) {
  return text
      .replaceAll('\r', '\n')
      .replaceAll(RegExp(r'[|¦]'), 'I')
      .replaceAll('§', '5')
      .toUpperCase();
}

String? _extractCardNumber(String fullText, List<String> lines) {
  final candidates = <String>[];

  final buffer = StringBuffer();
  for (var i = 0; i < fullText.length; i++) {
    final ch = fullText[i];
    if (_isDigitOrSeparator(ch)) {
      buffer.write(ch);
    } else {
      _addCardCandidate(buffer.toString(), candidates);
      buffer.clear();
    }
  }
  _addCardCandidate(buffer.toString(), candidates);

  for (final line in lines) {
    if (RegExp(r'\d').hasMatch(line) &&
        !RegExp(r'IFSC|ACCOUNT|A/C', caseSensitive: false).hasMatch(line)) {
      _addCardCandidate(line, candidates);
    }
  }

  String? best;
  for (final c in candidates) {
    final digits = _digitsOnly(c);
    if (digits.length < 13 || digits.length > 19) continue;
    if (isValidCard(digits)) {
      if (best == null || digits.length > _digitsOnly(best).length) {
        best = digits;
      }
    }
  }

  if (best == null) {
    for (final c in candidates) {
      final digits = _digitsOnly(c);
      if (digits.length >= 13 && digits.length <= 19) {
        if (best == null || digits.length > _digitsOnly(best).length) {
          best = digits;
        }
      }
    }
  }

  return best;
}

void _addCardCandidate(String chunk, List<String> out) {
  if (chunk.trim().isEmpty) return;
  final corrected = _fixOcrDigits(chunk);
  final digits = _digitsOnly(corrected);
  if (digits.length >= 12) out.add(corrected);
}

bool _isDigitOrSeparator(String ch) {
  final code = ch.codeUnitAt(0);
  return (code >= 48 && code <= 57) ||
      ch == ' ' ||
      ch == '-' ||
      ch == '.';
}

String _fixOcrDigits(String input) {
  final buffer = StringBuffer();
  for (var i = 0; i < input.length; i++) {
    final ch = input[i];
    if (ch == 'O' || ch == 'Q' || ch == 'D') {
      buffer.write('0');
    } else if (ch == 'I' || ch == 'L' || ch == '|') {
      buffer.write('1');
    } else if (ch == 'S') {
      buffer.write('5');
    } else if (ch == 'B') {
      buffer.write('8');
    } else if (ch == 'Z') {
      buffer.write('2');
    } else {
      buffer.write(ch);
    }
  }
  return buffer.toString();
}

String _digitsOnly(String s) {
  final buffer = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final code = s.codeUnitAt(i);
    if (code >= 48 && code <= 57) buffer.writeCharCode(code);
  }
  return buffer.toString();
}

String? _extractExpiry(String fullText, List<String> lines) {
  final patterns = [
    RegExp(
      r'(?:VALID\s*THRU|VALID\s*UNTIL|EXP(?:IRY)?|EXPIRES?)\s*[:\s]*(\d{2})[/\-.](\d{2,4})',
      caseSensitive: false,
    ),
    RegExp(r'\b(\d{2})[/\-.](\d{2,4})\b'),
    RegExp(r'\b(\d{2})(\d{2})\b'),
  ];

  for (final line in lines) {
    final upper = line.toUpperCase();
    final hasExpiryHint = upper.contains('VALID') ||
        upper.contains('EXP') ||
        upper.contains('THRU') ||
        upper.contains('MONTH');

    for (var p = 0; p < patterns.length; p++) {
      if (p == 2 && !hasExpiryHint) continue;
      final match = patterns[p].firstMatch(line);
      if (match != null) {
        final month = int.tryParse(match.group(1)!);
        var yearStr = match.group(2)!;
        if (month == null || month < 1 || month > 12) continue;

        if (yearStr.length == 4) yearStr = yearStr.substring(2);
        if (yearStr.length != 2) continue;

        if (int.tryParse(yearStr) == null) continue;

        return '${month.toString().padLeft(2, '0')}/$yearStr';
      }
    }
  }

  final globalExpiry = RegExp(
    r'(?:VALID|EXP)[^\d]{0,12}(\d{2})[/\-.](\d{2})',
    caseSensitive: false,
  ).firstMatch(fullText);
  if (globalExpiry != null) {
    final m = int.tryParse(globalExpiry.group(1)!);
    if (m != null && m >= 1 && m <= 12) {
      return '${m.toString().padLeft(2, '0')}/${globalExpiry.group(2)}';
    }
  }

  return null;
}
