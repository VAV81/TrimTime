class TimeSlot {
  final DateTime start;
  final DateTime end;

  TimeSlot({required this.start, required this.end});

  @override
  String toString() =>
      '${start.hour}:${start.minute} – ${end.hour}:${end.minute}';
}
