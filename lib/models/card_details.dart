class CardDetails {
  const CardDetails({
    this.cardNumber,
    this.expiryDate,
    this.cardHolderName,
    this.isValid = false,
    this.errorMessage,
  });

  final String? cardNumber;
  final String? expiryDate;
  final String? cardHolderName;
  final bool isValid;
  final String? errorMessage;

  String get maskedCardNumber {
    if (cardNumber == null || cardNumber!.length < 4) return '—';
    final digits = cardNumber!.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 4) return '—';
    final lastFour = digits.substring(digits.length - 4);
    return 'XXXX XXXX XXXX $lastFour';
  }

  bool get hasAnyData =>
      cardNumber != null || expiryDate != null || cardHolderName != null;

  CardDetails copyWith({
    String? cardNumber,
    String? expiryDate,
    String? cardHolderName,
    bool? isValid,
    String? errorMessage,
  }) {
    return CardDetails(
      cardNumber: cardNumber ?? this.cardNumber,
      expiryDate: expiryDate ?? this.expiryDate,
      cardHolderName: cardHolderName ?? this.cardHolderName,
      isValid: isValid ?? this.isValid,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}
