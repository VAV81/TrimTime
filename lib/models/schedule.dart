import 'package:cloud_firestore/cloud_firestore.dart';

class Schedule {
  final String id;
  final DateTime date;
  final String time;
  final String type;
  final int maxParticipants;
  final List<String> participants;

  Schedule({
    required this.id,
    required this.date,
    required this.time,
    required this.type,
    required this.maxParticipants,
    required this.participants,
  });

  factory Schedule.fromMap(Map<String, dynamic> data, String id) {
    return Schedule(
      id: id,
      date: (data['date'] as Timestamp).toDate(),
      time: data['time'] ?? '',
      type: data['type'] ?? '',
      maxParticipants: data['maxParticipants'] ?? 1,
      participants: List<String>.from(data['participants'] ?? []),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'date': date,
      'time': time,
      'type': type,
      'maxParticipants': maxParticipants,
      'participants': participants,
    };
  }
}
