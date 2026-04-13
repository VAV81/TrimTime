import 'app_exceptions.dart';

/// Обработчик исключений для преобразования ошибок в пользовательские исключения
class ExceptionHandler {
  /// Преобразует общее исключение в AppException
  static AppException handle(dynamic error) {
    if (error is AppException) {
      return error;
    }

    final errorString = error.toString().toLowerCase();

    // Обработка ошибок аутентификации
    if (errorString.contains('invalid') && errorString.contains('credentials')) {
      return AuthException.invalidCredentials();
    }
    if (errorString.contains('user not found')) {
      return AuthException.userNotFound();
    }
    if (errorString.contains('email already exists') ||
        errorString.contains('already registered')) {
      return AuthException.emailAlreadyExists();
    }
    if (errorString.contains('weak password')) {
      return AuthException.weakPassword();
    }

    // Обработка ошибок записей
    if (errorString.contains('slot') && errorString.contains('not available')) {
      return AppointmentException.slotNotAvailable();
    }
    if (errorString.contains('appointment') && errorString.contains('not found')) {
      return AppointmentException.notFound();
    }

    // Обработка сетевых ошибок
    if (errorString.contains('network') ||
        errorString.contains('connection') ||
        errorString.contains('socket')) {
      return NetworkException.noConnection();
    }
    if (errorString.contains('timeout')) {
      return NetworkException.timeout();
    }

    // Общая ошибка
    return DataException(
      error.toString(),
      originalError: error,
    );
  }

  /// Получает понятное сообщение для пользователя
  static String getUserMessage(dynamic error) {
    final appException = handle(error);
    return appException.message;
  }
}

