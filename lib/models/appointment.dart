// Модель Appointment подготовлена для freezed
// Для активации freezed выполните:
// flutter pub run build_runner build --delete-conflicting-outputs
// Затем раскомментируйте код ниже и удалите текущую реализацию

class Appointment {
  final String id;
  final String clientId;
  final String barberId;
  final DateTime dateTime;
  final String? service;
  final String? clientName;
  final String? dependentClientId;
  final String status;

  Appointment({
    required this.id,
    required this.clientId,
    required this.barberId,
    required this.dateTime,
    this.service,
    this.clientName,
    this.dependentClientId,
    this.status = 'scheduled',
  });

  factory Appointment.fromMap(Map<String, dynamic> data) {
    return Appointment(
      id: data['id'] as String,
      clientId: data['client_id'] as String,
      barberId: data['barber_id'] as String,
      dateTime: DateTime.parse(data['date_time'] as String),
      service: data['service'] as String?,
      clientName: data['client_name'] as String?,
      dependentClientId: data['dependent_client_id'] as String?,
      status: data['status'] as String? ?? 'scheduled',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'client_id': clientId,
      'barber_id': barberId,
      'date_time': dateTime.toIso8601String(),
      'service': service,
      'client_name': clientName,
      'dependent_client_id': dependentClientId,
      'status': status,
    };
  }

  Appointment copyWith({
    String? id,
    String? clientId,
    String? barberId,
    DateTime? dateTime,
    String? service,
    String? clientName,
    String? dependentClientId,
    String? status,
  }) {
    return Appointment(
      id: id ?? this.id,
      clientId: clientId ?? this.clientId,
      barberId: barberId ?? this.barberId,
      dateTime: dateTime ?? this.dateTime,
      service: service ?? this.service,
      clientName: clientName ?? this.clientName,
      dependentClientId: dependentClientId ?? this.dependentClientId,
      status: status ?? this.status,
    );
  }

  bool get isCompleted => status == 'completed';
  bool get isScheduled => status == 'scheduled';
  bool get isCancelled => status == 'cancelled';
  bool get isNoShow => status == 'no_show';
}
