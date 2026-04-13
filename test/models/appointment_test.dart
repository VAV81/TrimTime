import 'package:flutter_test/flutter_test.dart';
import 'package:trimtime/models/appointment.dart';

void main() {
  group('Appointment', () {
    test('должен создаваться из Map', () {
      final map = {
        'id': 'test-id',
        'client_id': 'client-id',
        'barber_id': 'barber-id',
        'date_time': '2024-01-01T10:00:00Z',
        'status': 'scheduled',
      };

      final appointment = Appointment.fromMap(map);

      expect(appointment.id, 'test-id');
      expect(appointment.clientId, 'client-id');
      expect(appointment.barberId, 'barber-id');
      expect(appointment.status, 'scheduled');
    });

    test('должен иметь правильные статусы', () {
      final scheduled = Appointment(
        id: '1',
        clientId: 'c1',
        barberId: 'b1',
        dateTime: DateTime.now(),
        status: 'scheduled',
      );

      final completed = scheduled.copyWith(status: 'completed');
      final cancelled = scheduled.copyWith(status: 'cancelled');
      final noShow = scheduled.copyWith(status: 'no_show');

      expect(scheduled.isScheduled, true);
      expect(completed.isCompleted, true);
      expect(cancelled.isCancelled, true);
      expect(noShow.isNoShow, true);
    });

    test('должен конвертироваться в Map', () {
      final appointment = Appointment(
        id: 'test-id',
        clientId: 'client-id',
        barberId: 'barber-id',
        dateTime: DateTime(2024, 1, 1, 10, 0),
        status: 'scheduled',
      );

      final map = appointment.toMap();

      expect(map['id'], 'test-id');
      expect(map['client_id'], 'client-id');
      expect(map['barber_id'], 'barber-id');
      expect(map['status'], 'scheduled');
    });
  });
}

