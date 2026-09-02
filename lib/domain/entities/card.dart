class Card {
  final String id;
  final String userId;
  final double stability;
  final double difficulty;
  final double retention;
  final int repetitions;
  final DateTime? dueDate;

  const Card({
    required this.id,
    required this.userId,
    required this.stability,
    required this.difficulty,
    required this.retention,
    required this.repetitions,
    this.dueDate,
  });

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'userId': userId,
      'stability': stability,
      'difficulty': difficulty,
      'retention': retention,
      'repetitions': repetitions,
      'dueDate': dueDate?.toIso8601String(),
    };
  }

  factory Card.fromJson(Map<String, dynamic> json) {
    return Card(
      id: json['id'] as String,
      userId: json['userId'] as String,
      stability: (json['stability'] as num).toDouble(),
      difficulty: (json['difficulty'] as num).toDouble(),
      retention: (json['retention'] as num).toDouble(),
      repetitions: json['repetitions'] as int,
      dueDate: json['dueDate'] != null
          ? DateTime.parse(json['dueDate'] as String)
          : null,
    );
  }
}
