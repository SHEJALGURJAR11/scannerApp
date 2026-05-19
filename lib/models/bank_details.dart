class BankDetails {
  const BankDetails({
    this.accountHolderName,
    this.accountNumber,
    this.ifscCode,
    this.errorMessage,
  });

  final String? accountHolderName;
  final String? accountNumber;
  final String? ifscCode;
  final String? errorMessage;

  bool get hasAnyData =>
      accountHolderName != null ||
      accountNumber != null ||
      ifscCode != null;

  BankDetails copyWith({
    String? accountHolderName,
    String? accountNumber,
    String? ifscCode,
    String? errorMessage,
  }) {
    return BankDetails(
      accountHolderName: accountHolderName ?? this.accountHolderName,
      accountNumber: accountNumber ?? this.accountNumber,
      ifscCode: ifscCode ?? this.ifscCode,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}
