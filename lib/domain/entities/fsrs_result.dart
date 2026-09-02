class FSRSUpdateResult {
  final String cardId;
  final double newStability;
  final double newDifficulty;
  final double newRetention;
  final int newInterval;
  final int newRepetitions;
  final DateTime nextDueDate;

  const FSRSUpdateResult({
    required this.cardId,
    required this.newStability,
    required this.newDifficulty,
    required this.newRetention,
    required this.newInterval,
    required this.newRepetitions,
    required this.nextDueDate,
  });

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'cardId': cardId,
      'newStability': newStability,
      'newDifficulty': newDifficulty,
      'newRetention': newRetention,
      'newInterval': newInterval,
      'newRepetitions': newRepetitions,
      'nextDueDate': nextDueDate.toIso8601String(),
    };
  }

  factory FSRSUpdateResult.fromJson(Map<String, dynamic> json) {
    return FSRSUpdateResult(
      cardId: json['cardId'] as String,
      newStability: (json['newStability'] as num).toDouble(),
      newDifficulty: (json['newDifficulty'] as num).toDouble(),
      newRetention: (json['newRetention'] as num).toDouble(),
      newInterval: json['newInterval'] as int,
      newRepetitions: json['newRepetitions'] as int,
      nextDueDate: DateTime.parse(json['nextDueDate'] as String),
    );
  }
}
