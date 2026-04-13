class BlockedTimeSlot {
  final String id;
  final String barberId;
  final DateTime startTime;
  final DateTime endTime;
  final String? reason;
  final String? notes;

  BlockedTimeSlot({
    required this.id,
    required this.barberId,
    required this.startTime,
    required this.endTime,
    this.reason,
    this.notes,
  });

  factory BlockedTimeSlot.fromMap(Map<String, dynamic> data) {
    return BlockedTimeSlot(
      id: data['id'] as String,
      barberId: data['barber_id'] as String,
      startTime: DateTime.parse(data['start_time'] as String),
      endTime: DateTime.parse(data['end_time'] as String),
      reason: data['reason'] as String?,
      notes: data['notes'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'barber_id': barberId,
      'start_time': startTime.toIso8601String(),
      'end_time': endTime.toIso8601String(),
      'reason': reason,
      'notes': notes,
    };
  }

  String get reasonLabel {
    switch (reason?.toLowerCase()) {
      case 'lunch':
      case 'обед':
        return 'Обед';
      case 'break':
      case 'перерыв':
        return 'Перерыв';
      case 'unavailable':
      case 'недоступен':
        return 'Недоступен';
      case 'holiday':
      case 'отпуск':
        return 'Отпуск';
      default:
        return reason ?? 'Заблокировано';
    }
  }
}

