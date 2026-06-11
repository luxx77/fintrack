class FinanceRecord {
  final String id;
  final double amount;
  final String currency;
  final String type;
  final String category;
  final String reason;
  final DateTime date;

  const FinanceRecord({
    required this.id,
    required this.amount,
    required this.currency,
    required this.type,
    required this.category,
    required this.reason,
    required this.date,
  });

  factory FinanceRecord.fromJson(Map<String, dynamic> json) {
    return FinanceRecord(
      id: json['id'] as String,
      amount: (json['amount'] as num).toDouble(),
      currency: json['currency'] as String,
      type: json['type'] as String,
      category: json['category'] as String,
      reason: json['reason'] as String,
      date: DateTime.parse(json['date'] as String),
    );
  }
}
