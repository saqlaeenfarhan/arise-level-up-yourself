import 'date_utils.dart';

class FreezePeriod {
  const FreezePeriod({
    required this.id,
    required this.startDateKey,
    required this.endDateKey,
    required this.reason,
    required this.createdAt,
  });

  final String id;
  final String startDateKey;
  final String endDateKey;
  final String reason;
  final DateTime createdAt;

  bool containsDate(DateTime date) {
    final key = SystemDateUtils.toDateKey(date);
    return key.compareTo(startDateKey) >= 0 && key.compareTo(endDateKey) <= 0;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'start_date': startDateKey,
      'end_date': endDateKey,
      'reason': reason,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory FreezePeriod.fromMap(Map<String, dynamic> map) {
    return FreezePeriod(
      id: map['id'] as String,
      startDateKey: map['start_date'] as String,
      endDateKey: map['end_date'] as String,
      reason: (map['reason'] as String?) ?? 'Rest / Recovery',
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
