import '../models/bank_details.dart';
import 'name_extractor.dart';

/// Parses raw OCR text from a bank passbook into structured [BankDetails].
BankDetails parsePassbook(String rawText) {
  if (rawText.trim().isEmpty) {
    return const BankDetails(errorMessage: 'No text detected from scan.');
  }

  final normalized = _normalizePassbookText(rawText);
  final lines = normalized
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();

  final ifscCode = _extractIfsc(normalized, lines);
  final accountNumber = _extractAccountNumber(normalized, lines, ifscCode);
  final accountHolderName = extractPersonName(
    lines: lines,
    context: NameContext.passbook,
    excludeFragments: [
      if (accountNumber != null) accountNumber,
      if (ifscCode != null) ifscCode,
    ],
  );

  if (accountNumber == null &&
      accountHolderName == null &&
      ifscCode == null) {
    return const BankDetails(
      errorMessage:
          'Could not extract passbook details. Try a clearer image.',
    );
  }

  return BankDetails(
    accountHolderName: accountHolderName,
    accountNumber: accountNumber,
    ifscCode: ifscCode,
  );
}

String _normalizePassbookText(String text) {
  return text
      .replaceAll('\r', '\n')
      .replaceAll(RegExp(r'[|¦]'), 'I')
      .toUpperCase();
}

// ─── IFSC ───────────────────────────────────────────────────────────────────

String? _extractIfsc(String fullText, List<String> lines) {
  final candidates = <_ScoredValue>[];

  void addCandidate(String? code, int score) {
    final normalized = _normalizeIfsc(code);
    if (normalized != null) {
      candidates.add(_ScoredValue(normalized, score));
    }
  }

  // 1) Label on same line: IFSC CODE : SBIN0001234 / IFSC - HDFC0000456
  final labelPatterns = [
    RegExp(
      r'IFSC(?:\s*/\s*MICR)?(?:\s*CODE)?\s*[:\-]?\s*([A-Z0-9\s\-]{8,16})',
      caseSensitive: false,
    ),
    RegExp(
      r'IFS\s*C\s*[:\-]?\s*([A-Z0-9\s\-]{8,16})',
      caseSensitive: false,
    ),
  ];

  for (final line in lines) {
    for (final pattern in labelPatterns) {
      final match = pattern.firstMatch(line);
      if (match != null) {
        addCandidate(match.group(1), 200);
      }
    }

    // Label only on line — code may be on next line.
    if (RegExp(r'^IFSC(?:\s*CODE)?\s*[:\-]?\s*$', caseSensitive: false)
        .hasMatch(line.trim())) {
      final idx = lines.indexOf(line);
      if (idx + 1 < lines.length) {
        addCandidate(lines[idx + 1], 190);
      }
    }
  }

  // 2) Scan every line (compact) for embedded IFSC.
  for (final line in lines) {
    if (RegExp(r'IFSC|IFS\s*C', caseSensitive: false).hasMatch(line)) {
      final compact = _alphaNumOnly(line);
      for (final m in _findIfscInString(compact)) {
        addCandidate(m, 180);
      }
    }
  }

  // 3) Global scan — all 11-char IFSC-shaped tokens in full text.
  final fullCompact = _alphaNumOnly(fullText);
  for (final m in _findIfscInString(fullCompact)) {
    var score = 100;
    // Boost if near IFSC keyword in original text.
    final idx = fullCompact.indexOf(m);
    if (idx > 0) {
      final windowStart = (idx - 20).clamp(0, fullCompact.length);
      final window = fullText.substring(
        windowStart.clamp(0, fullText.length),
        (idx + 20).clamp(0, fullText.length),
      );
      if (RegExp(r'IFSC|IFS', caseSensitive: false).hasMatch(window)) {
        score += 80;
      }
    }
    addCandidate(m, score);
  }

  // 4) Spaced IFSC: SBIN 0001234 / SBIN-000-1234
  final spacedPattern = RegExp(
    r'([A-Z]{4})[\s\-]*[O0][\s\-]*([A-Z0-9]{3})[\s\-]*([A-Z0-9]{3})',
    caseSensitive: false,
  );
  for (final line in lines) {
    final m = spacedPattern.firstMatch(line.replaceAll(RegExp(r'[^A-Z0-9\s\-]'), ' '));
    if (m != null) {
      addCandidate('${m.group(1)}0${m.group(2)}${m.group(3)}', 170);
    }
  }

  if (candidates.isEmpty) return null;

  candidates.sort((a, b) => b.score.compareTo(a.score));

  final seen = <String>{};
  for (final c in candidates) {
    if (seen.add(c.value)) return c.value;
  }
  return candidates.first.value;
}

Iterable<String> _findIfscInString(String compact) sync* {
  if (compact.length < 11) return;

  // Strict: AAAA0XXXXXX
  final strict = RegExp(r'[A-Z]{4}0[A-Z0-9]{6}');
  for (final m in strict.allMatches(compact)) {
    yield m.group(0)!;
  }

  // Loose 5th char O/0 confusion: AAAAOXXXXXX → normalize to 0
  final loose = RegExp(r'[A-Z]{4}[O0][A-Z0-9]{6}');
  for (final m in loose.allMatches(compact)) {
    final raw = m.group(0)!;
    yield '${raw.substring(0, 4)}0${raw.substring(5)}';
  }
}

String? _normalizeIfsc(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;

  var code = _alphaNumOnly(raw).toUpperCase();

  // Apply OCR fixes only in IFSC context.
  code = _fixIfscOcr(code);

  if (code.length < 11) return null;

  // Extract first valid 11-char window if longer string attached.
  final match = RegExp(r'[A-Z]{4}0[A-Z0-9]{6}').firstMatch(code);
  if (match != null) code = match.group(0)!;

  if (code.length != 11) return null;
  if (!_isValidIfscFormat(code)) return null;

  return code;
}

String _fixIfscOcr(String code) {
  final buffer = StringBuffer();
  for (var i = 0; i < code.length; i++) {
    var ch = code[i];
    if (i < 4) {
      // Bank code — letters only.
      if (ch == '0') {
        ch = 'O';
      } else if (ch == '1') {
        ch = 'I';
      } else if (ch == '5') {
        ch = 'S';
      } else if (ch == '8') {
        ch = 'B';
      }
    } else if (i == 4) {
      // 5th char must be 0.
      if (ch == 'O' || ch == 'Q' || ch == 'D') ch = '0';
    } else {
      // Branch code — alphanumeric.
      if (ch == 'O' || ch == 'Q') {
        ch = '0';
      } else if (ch == 'I' || ch == 'L') {
        ch = '1';
      } else if (ch == 'S') {
        ch = '5';
      } else if (ch == 'B') {
        ch = '8';
      } else if (ch == 'Z') {
        ch = '2';
      }
    }
    buffer.write(ch);
  }
  return buffer.toString();
}

bool _isValidIfscFormat(String code) {
  if (code.length != 11) return false;
  if (!RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(code)) return false;

  // Reject obvious non-IFSC tokens (English words that accidentally match).
  const falsePrefixes = {
    'ACCO', 'ACNT', 'NAME', 'BANK', 'BRAN', 'PASS', 'BOOK',
    'HOLD', 'CUST', 'MICR', 'DATE', 'BALA',
  };
  if (falsePrefixes.contains(code.substring(0, 4))) return false;

  return true;
}

// ─── Account number ─────────────────────────────────────────────────────────

String? _extractAccountNumber(
  String fullText,
  List<String> lines,
  String? ifsc,
) {
  final candidates = <_ScoredValue>[];

  for (final line in lines) {
    final upper = line.toUpperCase();

    if (RegExp(
      r'IFSC|IFS\s*C|MICR|BRANCH|DATE|BALANCE|CURRENCY|SR\s*NO|PIN\s*CODE|PAN',
      caseSensitive: false,
    ).hasMatch(upper)) {
      continue;
    }

    // Skip lines that contain an IFSC-shaped code (avoid digit bleed).
    if (_findIfscInString(_alphaNumOnly(line)).isNotEmpty) continue;

    final labelMatch = RegExp(
      r'(?:A/?C|ACCOUNT)\s*(?:NO|NUMBER|#)?\s*[:\-#]?\s*([0-9OIlBZS][0-9OIlBZS\s\-]{7,17}[0-9OIlBZS])',
      caseSensitive: false,
    ).firstMatch(line);

    if (labelMatch != null) {
      final digits = _fixAndExtractDigits(labelMatch.group(1)!);
      if (_isPlausibleAccountNumber(digits)) {
        candidates.add(_ScoredValue(digits, 150 + digits.length));
      }
    }

    final digitRuns = RegExp(r'\b[0-9OIlBZS][0-9OIlBZS\s\-]{7,16}[0-9OIlBZS]\b').allMatches(line);
    for (final run in digitRuns) {
      final digits = _fixAndExtractDigits(run.group(0)!);
      if (ifsc != null && (digits.contains(ifsc) || ifsc.contains(digits))) {
        continue;
      }
      if (_isPlausibleAccountNumber(digits)) {
        var score = digits.length;
        if (upper.contains('ACCOUNT') || upper.contains('A/C')) score += 50;
        if (ifsc != null && line.contains(ifsc)) score -= 30;
        candidates.add(_ScoredValue(digits, score));
      }
    }
  }

  final globalLabel = RegExp(
    r'(?:A/?C|ACCOUNT)\s*(?:NO|NUMBER)?\s*[:\-#]?\s*([0-9OIlBZS]{9,18})',
    caseSensitive: false,
  ).firstMatch(fullText);
  if (globalLabel != null) {
    final digits = _fixAndExtractDigits(globalLabel.group(1)!);
    if (_isPlausibleAccountNumber(digits)) {
      candidates.add(_ScoredValue(digits, 120));
    }
  }

  if (candidates.isEmpty) return null;

  candidates.sort((a, b) => b.score.compareTo(a.score));

  final seen = <String>{};
  for (final c in candidates) {
    if (seen.add(c.value)) return c.value;
  }
  return candidates.first.value;
}

bool _isPlausibleAccountNumber(String digits) {
  if (digits.length < 9 || digits.length > 18) return false;
  if (RegExp(r'^(\d)\1+$').hasMatch(digits)) return false;
  return true;
}

String _fixAndExtractDigits(String input) {
  final fixed = StringBuffer();
  for (var i = 0; i < input.length; i++) {
    final ch = input[i].toUpperCase();
    if (ch == 'O' || ch == 'Q' || ch == 'D') {
      fixed.write('0');
    } else if (ch == 'I' || ch == 'L' || ch == '|') {
      fixed.write('1');
    } else if (ch == 'S') {
      fixed.write('5');
    } else if (ch == 'B') {
      fixed.write('8');
    } else if (ch == 'Z') {
      fixed.write('2');
    } else if (ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57) {
      fixed.write(ch);
    }
  }
  return fixed.toString();
}

String _alphaNumOnly(String input) {
  return input.replaceAll(RegExp(r'[^A-Z0-9]'), '');
}

class _ScoredValue {
  _ScoredValue(this.value, this.score);
  final String value;
  final int score;
}
