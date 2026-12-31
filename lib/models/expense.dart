class Expense {
  const Expense({
    this.id,
    required this.title,
    required this.amountCents,
    required this.spentAt,
    required this.createdAt,
  });

  final int? id;
  final String title;
  final int amountCents;
  final DateTime spentAt;
  final DateTime createdAt;

  double get amount => amountCents / 100.0;

  Expense copyWith({
    int? id,
    String? title,
    int? amountCents,
    DateTime? spentAt,
    DateTime? createdAt,
  }) {
    return Expense(
      id: id ?? this.id,
      title: title ?? this.title,
      amountCents: amountCents ?? this.amountCents,
      spentAt: spentAt ?? this.spentAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'title': title,
      'amount_cents': amountCents,
      'spent_at': spentAt.millisecondsSinceEpoch,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  factory Expense.fromMap(Map<String, Object?> map) {
    return Expense(
      id: map['id'] as int?,
      title: map['title'] as String,
      amountCents: map['amount_cents'] as int,
      spentAt: DateTime.fromMillisecondsSinceEpoch(map['spent_at'] as int),
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    );
  }
}
