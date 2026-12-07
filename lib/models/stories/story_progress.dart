import 'package:flutter/foundation.dart';

@immutable
class StoryProgress {
  const StoryProgress({
    required this.line,
    required this.total,
    required this.updatedAt,
    required this.completed,
  });

  final int line;
  final int total;
  final DateTime updatedAt;
  final bool completed;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'line': line,
        'total': total,
        'updatedAt': updatedAt.toIso8601String(),
        'completed': completed,
      };

  /// Descarta progreso corrupto; la lectura nunca debe tumbar el lector.
  static StoryProgress? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? line = raw['line'];
    final Object? total = raw['total'];
    final Object? completed = raw['completed'];
    final Object? updatedAt = raw['updatedAt'];
    if (line is! int || total is! int || total < 0) return null;
    final DateTime parsedUpdatedAt = updatedAt is String
        ? DateTime.tryParse(updatedAt) ?? DateTime.now().toUtc()
        : DateTime.now().toUtc();
    final int clampedTotal = total;
    final int clampedLine =
        clampedTotal == 0 ? 0 : line.clamp(0, clampedTotal - 1).toInt();
    return StoryProgress(
      line: clampedLine,
      total: clampedTotal,
      updatedAt: parsedUpdatedAt,
      completed: completed == true,
    );
  }
}
