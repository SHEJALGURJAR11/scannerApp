/// Validates a card number using the Luhn (mod 10) algorithm.
bool isValidCard(String cardNumber) {
  final digits = _extractDigits(cardNumber);
  if (digits.length < 13 || digits.length > 19) return false;

  var sum = 0;
  var alternate = false;

  for (var i = digits.length - 1; i >= 0; i--) {
    var digit = digits.codeUnitAt(i) - 48;
    if (alternate) {
      digit *= 2;
      if (digit > 9) digit -= 9;
    }
    sum += digit;
    alternate = !alternate;
  }

  return sum % 10 == 0;
}

String _extractDigits(String input) {
  final buffer = StringBuffer();
  for (var i = 0; i < input.length; i++) {
    final code = input.codeUnitAt(i);
    if (code >= 48 && code <= 57) {
      buffer.writeCharCode(code);
    }
  }
  return buffer.toString();
}
