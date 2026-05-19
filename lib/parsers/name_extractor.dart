enum NameContext { card, passbook }

/// Extracts a person's name from OCR lines using labels, layout, and heuristics.
String? extractPersonName({
  required List<String> lines,
  required NameContext context,
  String? excludeContains,
  List<String>? excludeFragments,
}) {
  final excludes = <String>[
    if (excludeContains != null) excludeContains,
    ...?excludeFragments,
  ];
  final normalized = lines
      .map((l) => _normalizeLine(l))
      .where((l) => l.isNotEmpty)
      .toList();

  if (normalized.isEmpty) return null;

  final merged = _mergeFragmentedNameLines(normalized, context);
  final candidates = <_NameCandidate>[];

  // Pass 1: label-based extraction.
  for (var i = 0; i < merged.length; i++) {
    final fromLabel = _extractFromLabels(merged, i, context);
    if (fromLabel != null) {
      candidates.add(_NameCandidate(fromLabel, 400));
    }
  }

  // Pass 2: context anchors (card number / expiry line for cards).
  if (context == NameContext.card) {
    final cardLineIdx = _findCardNumberLineIndex(merged);
    final expiryIdx = _findExpiryLineIndex(merged);

    for (var i = 0; i < merged.length; i++) {
      if (_isCardMetadataLine(merged[i])) continue;
      if (!_isLikelyPersonName(merged[i], context)) continue;
      if (_shouldExclude(merged[i], excludes)) continue;

      var score = 80;
      if (cardLineIdx != null && i > cardLineIdx && i <= cardLineIdx + 4) {
        score += 60;
      }
      if (expiryIdx != null && (i - expiryIdx).abs() <= 2) score += 50;
      if (i >= merged.length - 3) score += 40; // embossed name at bottom

      final name = _finalizeName(merged[i]);
      if (name != null) candidates.add(_NameCandidate(name, score));
    }

    // Pass 2b: join 2–3 consecutive short alpha lines after card number.
    if (cardLineIdx != null) {
      final joined = _joinConsecutiveNameLines(
        merged,
        cardLineIdx + 1,
        3,
        context,
      );
      if (joined != null) {
        candidates.add(_NameCandidate(joined, 350));
      }
    }
  }

  // Pass 3: general heuristic scoring.
  for (var i = 0; i < merged.length; i++) {
    final line = merged[i];
    if (context == NameContext.card && _isCardMetadataLine(line)) continue;
    if (!_isLikelyPersonName(line, context)) continue;
    if (_shouldExclude(line, excludes)) continue;

    var score = 60;
    final words = _nameWords(line);
    if (words.length >= 2 && words.length <= 4) score += 30;
    if (context == NameContext.passbook && i < merged.length ~/ 2) {
      score += 20;
    }
    score -= _junkWordPenalty(line, context);

    final name = _finalizeName(line);
    if (name != null && score >= 50) {
      candidates.add(_NameCandidate(name, score));
    }
  }

  // Pass 4: passbook — merge name fragments in first half of document.
  if (context == NameContext.passbook) {
    for (var i = 0; i < merged.length && i < merged.length ~/ 2 + 2; i++) {
      final joined = _joinConsecutiveNameLines(merged, i, 3, context);
      if (joined != null) {
        var score = 120;
        if (i < merged.length ~/ 3) score += 40;
        score -= _junkWordPenalty(joined, context);
        if (score >= 80) candidates.add(_NameCandidate(joined, score));
      }
    }
  }

  if (candidates.isEmpty) return null;

  candidates.sort((a, b) => b.score.compareTo(a.score));

  final seen = <String>{};
  for (final c in candidates) {
    final key = c.name.toUpperCase();
    if (seen.add(key)) return c.name;
  }
  return candidates.first.name;
}

// ─── Line merging & OCR fixes ───────────────────────────────────────────────

List<String> _mergeFragmentedNameLines(List<String> lines, NameContext context) {
  final result = <String>[];
  var i = 0;

  while (i < lines.length) {
    final line = lines[i];

    // "J O H N" or "J O H N   D O E" → single line
    final deSpaced = _collapseSpacedLetters(line);
    if (deSpaced != line) {
      result.add(deSpaced);
      i++;
      continue;
    }

    // Two lines each look like name parts: "RAHUL" + "KUMAR SHARMA"
    if (i + 1 < lines.length &&
        _isNameFragment(line) &&
        _isNameFragment(lines[i + 1]) &&
        !_lineHasLabel(line) &&
        !_lineHasLabel(lines[i + 1])) {
      final combined = '${line} ${lines[i + 1]}';
      if (_isLikelyPersonName(combined, context) &&
          _junkWordPenalty(combined, context) < 40) {
        result.add(combined);
        i += 2;
        continue;
      }
    }

    result.add(line);
    i++;
  }

  return result;
}

String _collapseSpacedLetters(String line) {
  if (_digitRatio(line) > 0.1) return line;

  // Double spaces often separate embossed name words: "J O H N   D O E"
  final groups = line.trim().split(RegExp(r'\s{2,}'));
  if (groups.length > 1) {
    final words = groups
        .map(_collapseLetterGroup)
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length >= 2) return words.join(' ');
  }

  return _collapseLetterGroup(line);
}

String _collapseLetterGroup(String group) {
  final parts = group.trim().split(RegExp(r'\s+'));
  if (parts.length < 3) return group;

  final singleCharCount = parts.where((p) => p.length == 1 && _isAlpha(p)).length;
  if (singleCharCount < parts.length * 0.6) return group;

  return parts.where((p) => p.length == 1 && _isAlpha(p)).join();
}

String _normalizeLine(String line) => line.trim().toUpperCase();

/// Fix digit→letter OCR errors only on alpha-dominant strings (not card numbers).
String _fixNameOcrChars(String text) {
  if (_digitRatio(text) > 0.15) return text;

  final buffer = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (ch == '0') {
      buffer.write('O');
    } else if (ch == '1') {
      buffer.write('I');
    } else if (ch == '5') {
      buffer.write('S');
    } else if (ch == '8') {
      buffer.write('B');
    } else {
      buffer.write(ch);
    }
  }
  return buffer.toString();
}

double _digitRatio(String text) {
  if (text.isEmpty) return 0;
  final digits = text.replaceAll(RegExp(r'\D'), '').length;
  return digits / text.replaceAll(RegExp(r'\s'), '').length;
}

// ─── Label extraction ───────────────────────────────────────────────────────

String? _extractFromLabels(List<String> lines, int index, NameContext ctx) {
  final line = lines[index];

  final patterns = ctx == NameContext.card
      ? [
          RegExp(
            r'(?:CARD\s*HOLDER|CARDHOLDER|HOLDER\s*NAME|NAME\s+ON\s+CARD)\s*[:\-]?\s*(.+)',
            caseSensitive: false,
          ),
          RegExp(r'^NAME\s*[:\-]\s*(.+)$', caseSensitive: false),
        ]
      : [
          RegExp(
            r"(?:NAME\s+OF\s+)?(?:A/?C|ACCOUNT)\s*HOLDER(?:'?S)?(?:\s*NAME)?\s*[:\-]?\s*(.+)",
            caseSensitive: false,
          ),
          RegExp(
            r'(?:CUSTOMER|CLIENT|BENEFICIARY|DEPOSITOR|FATHER|GUARDIAN)\s*(?:NAME)?\s*[:\-]?\s*(.+)',
            caseSensitive: false,
          ),
          RegExp(r'^NAME\s*[:\-]\s*(.+)$', caseSensitive: false),
          RegExp(r'^NAME\s+(.+)$', caseSensitive: false),
          RegExp(r'^HOLDER\s*NAME\s*[:\-]?\s*(.+)$', caseSensitive: false),
        ];

  for (final pattern in patterns) {
    final match = pattern.firstMatch(line);
    if (match == null) continue;

    var captured = match.group(1)!.trim();
    captured = captured.split(RegExp(r'\s{2,}|IFSC|A/?C|MICR|VALID|EXP')).first.trim();

    if (_isLikelyPersonName(captured, ctx)) {
      return _finalizeName(captured);
    }

    // Value on next line(s).
    if (index + 1 < lines.length) {
      final next = lines[index + 1];
      if (_isLikelyPersonName(next, ctx)) return _finalizeName(next);

      if (index + 2 < lines.length) {
        final combined = '${lines[index + 1]} ${lines[index + 2]}';
        if (_isLikelyPersonName(combined, ctx)) return _finalizeName(combined);
      }
    }
  }

  // Label-only line: "NAME" / "CARD HOLDER"
  if (RegExp(
    r'^(?:NAME|CARD\s*HOLDER|HOLDER\s*NAME)\s*[:\-]?\s*$',
    caseSensitive: false,
  ).hasMatch(line)) {
    if (index + 1 < lines.length) {
      final joined = _joinConsecutiveNameLines(lines, index + 1, 2, ctx);
      if (joined != null) return joined;
      return _finalizeName(lines[index + 1]);
    }
  }

  return null;
}

String? _joinConsecutiveNameLines(
  List<String> lines,
  int start,
  int maxLines,
  NameContext context,
) {
  final parts = <String>[];
  for (var i = start; i < lines.length && i < start + maxLines; i++) {
    final line = lines[i];
    if (_lineHasLabel(line) || !_isNameFragment(line)) break;
    if (_isCardMetadataLine(line)) break;
    if (_junkWordPenalty(line, context) > 40) break;
    parts.add(line);
  }
  if (parts.isEmpty) return null;
  final combined = parts.join(' ');
  return _finalizeName(combined);
}

// ─── Validation & scoring ───────────────────────────────────────────────────

bool _isLikelyPersonName(String text, NameContext ctx) {
  if (_digitRatio(text) > 0.15) return false;

  final cleaned = _fixNameOcrChars(text)
      .replaceAll(RegExp(r'[^A-Za-z\s]'), ' ')
      .trim();
  if (cleaned.length < 3) return false;

  final words = _nameWords(cleaned);
  if (words.isEmpty || words.length > 6) return false;

  // Allow single word only if long enough (mononyms).
  if (words.length == 1) return words.first.length >= 4;

  if (words.length < 2) return false;

  for (final w in words) {
    if (w.length < 2 || w.length > 18) return false;
    if (!_isAlpha(w)) return false;
  }

  if (_junkWordPenalty(cleaned, ctx) >= 60) return false;

  return true;
}

bool _isNameFragment(String line) {
  if (line.length < 2 || line.length > 30) return false;
  if (_digitRatio(line) > 0.1) return false;
  if (_lineHasLabel(line)) return false;
  final words = _nameWords(line);
  if (words.isEmpty || words.length > 3) return false;
  return words.every((w) => w.length >= 2 && _isAlpha(w));
}

bool _isCardMetadataLine(String line) {
  return RegExp(
    r'\b(?:VALID|THRU|EXP|MONTH|YEAR|FROM|INTERNATIONAL|GLOBAL)\b|'
    r'\d{2}[/\-.]\d{2}',
    caseSensitive: false,
  ).hasMatch(line);
}

bool _lineHasLabel(String line) {
  return RegExp(
    r'\b(?:NAME|HOLDER|IFSC|MICR|ACCOUNT|VALID|EXP|BANK|BRANCH)\b|'
    r'A/?C\s*NO|CARD\s*NO',
    caseSensitive: false,
  ).hasMatch(line);
}

List<String> _nameWords(String text) {
  return text
      .split(RegExp(r'\s+'))
      .where((w) => w.length >= 2)
      .toList();
}

bool _isAlpha(String s) => RegExp(r'^[A-Za-z]+$').hasMatch(s);

bool _shouldExclude(String line, List<String> excludes) {
  for (final ex in excludes) {
    if (ex.isNotEmpty && line.contains(ex)) return true;
  }
  return false;
}

int _junkWordPenalty(String text, NameContext ctx) {
  const cardJunk = {
    'VISA', 'MASTERCARD', 'MASTER', 'AMEX', 'AMERICAN', 'EXPRESS',
    'RUPAY', 'DEBIT', 'CREDIT', 'PLATINUM', 'GOLD', 'TITANIUM',
    'WORLD', 'ELITE', 'REWARDS', 'SIGNATURE', 'INFINITE', 'CLASSIC',
    'VALID', 'THRU', 'FROM', 'MONTH', 'YEAR', 'BANK', 'CARD',
    'MEMBER', 'SINCE', 'AUTHORIZED', 'GLOBAL', 'INTERNATIONAL',
  };

  const passbookJunk = {
    'BANK', 'BRANCH', 'INDIA', 'STATE', 'LIMITED', 'LTD', 'PRIVATE',
    'PASSBOOK', 'STATEMENT', 'SAVING', 'SAVINGS', 'CURRENT', 'SCHEME',
    'NAGAR', 'COLONY', 'ROAD', 'STREET', 'DISTRICT', 'PINCODE',
    'MUMBAI', 'DELHI', 'BANGALORE', 'CHENNAI', 'KOLKATA', 'HYDERABAD',
    'PUNE', 'AHMEDABAD', 'JAIPUR', 'LUCKNOW', 'NEFT', 'RTGS', 'IMPS',
    'HDFC', 'ICICI', 'AXIS', 'KOTAK', 'SBIN', 'CANARA', 'UNION',
    'PUNJAB', 'NATIONAL', 'COOPERATIVE', 'SAHAKARI', 'GRAMIN',
  };

  final junk = ctx == NameContext.card ? cardJunk : passbookJunk;
  var penalty = 0;
  for (final word in text.toUpperCase().split(' ')) {
    if (junk.contains(word)) penalty += 35;
  }
  return penalty;
}

String? _finalizeName(String raw) {
  var text = _fixNameOcrChars(raw.toUpperCase());

  text = text.replaceAll(
    RegExp(
      r'^(?:MR\.?|MRS\.?|MS\.?|SHRI\.?|SMT\.?|DR\.?|M/S\.?|S/O\.?|W/O\.?|D/O\.?|C/O\.?)\s+',
      caseSensitive: false,
    ),
    '',
  );

  text = text.replaceAll(
    RegExp(
      r'^(?:NAME|HOLDER|CUSTOMER|CARD\s*HOLDER|BENEFICIARY)\s*[:\-]?\s*',
      caseSensitive: false,
    ),
    '',
  );

  final words = text
      .replaceAll(RegExp(r'[^A-Za-z\s]'), ' ')
      .split(RegExp(r'\s+'))
      .where((w) => w.length >= 2)
      .toList();

  if (words.isEmpty) return null;
  if (words.length == 1 && words.first.length < 4) return null;

  final filtered = _stripJunkWordsFromName(words);
  if (filtered.isEmpty) return null;
  if (filtered.length == 1 && filtered.first.length < 4) return null;

  return filtered
      .map((w) => '${w[0]}${w.substring(1).toLowerCase()}')
      .join(' ');
}

List<String> _stripJunkWordsFromName(List<String> words) {
  const junk = {
    'VISA', 'MASTERCARD', 'MASTER', 'AMEX', 'RUPAY', 'DEBIT', 'CREDIT',
    'PLATINUM', 'GOLD', 'TITANIUM', 'WORLD', 'ELITE', 'REWARDS', 'SIGNATURE',
    'BANK', 'BRANCH', 'INDIA', 'LIMITED', 'LTD', 'PRIVATE', 'PASSBOOK',
    'HDFC', 'ICICI', 'AXIS', 'SBI', 'STATE',
  };
  return words.where((w) => !junk.contains(w.toUpperCase())).toList();
}

int? _findCardNumberLineIndex(List<String> lines) {
  for (var i = 0; i < lines.length; i++) {
    if (_digitRatio(lines[i]) < 0.5) continue;
    final digits = lines[i].replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 13) return i;
  }
  return null;
}

int? _findExpiryLineIndex(List<String> lines) {
  for (var i = 0; i < lines.length; i++) {
    if (RegExp(r'VALID|THRU|EXP|MONTH|YEAR', caseSensitive: false)
        .hasMatch(lines[i])) {
      return i;
    }
    if (RegExp(r'\d{2}[/\-.]\d{2}').hasMatch(lines[i])) return i;
  }
  return null;
}

class _NameCandidate {
  _NameCandidate(this.name, this.score);
  final String name;
  final int score;
}
