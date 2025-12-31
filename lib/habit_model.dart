class Habit {
  final String id;
  final String habitName;
  final bool isCompleted;
  final DateTime date;

  Habit({
    required this.id, 
    required this.habitName, 
    required this.isCompleted, 
    required this.date
  });

  factory Habit.fromJson(Map<String, dynamic> json) {
    return Habit(
      id: json['id'],
      habitName: json['habit_name'] ?? '',
      isCompleted: json['is_completed'] ?? false,
      date: DateTime.parse(json['date'] ?? DateTime.now().toIso8601String()),
    );
  }
}