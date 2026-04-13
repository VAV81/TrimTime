import 'package:flutter_test/flutter_test.dart';
import 'package:trimtime/exceptions/app_exceptions.dart';
import 'package:trimtime/exceptions/exception_handler.dart';

void main() {
  group('ExceptionHandler', () {
    test('должен обрабатывать AuthException', () {
      final exception = AuthException.invalidCredentials();
      final handled = ExceptionHandler.handle(exception);
      
      expect(handled, isA<AuthException>());
      expect(handled.message, contains('Неверный'));
    });

    test('должен обрабатывать AppointmentException', () {
      final exception = AppointmentException.slotNotAvailable();
      final handled = ExceptionHandler.handle(exception);
      
      expect(handled, isA<AppointmentException>());
      expect(handled.message, contains('занято'));
    });

    test('должен преобразовывать строковые ошибки в AppException', () {
      final error = 'Invalid credentials';
      final handled = ExceptionHandler.handle(error);
      
      expect(handled, isA<AppException>());
    });

    test('должен возвращать понятное сообщение для пользователя', () {
      final error = AuthException.invalidCredentials();
      final message = ExceptionHandler.getUserMessage(error);
      
      expect(message, isNotEmpty);
      expect(message, contains('Неверный'));
    });
  });
}

