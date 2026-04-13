/// Базовый класс для всех исключений приложения
abstract class AppException implements Exception {
  final String message;
  final String? code;
  final dynamic originalError;

  const AppException(
    this.message, {
    this.code,
    this.originalError,
  });

  @override
  String toString() => message;
}

/// Исключение аутентификации
class AuthException extends AppException {
  const AuthException(
    super.message, {
    super.code,
    super.originalError,
  });

  factory AuthException.invalidCredentials() {
    return const AuthException('Неверный номер телефона или пароль');
  }

  factory AuthException.userNotFound() {
    return const AuthException('Пользователь не найден');
  }

  factory AuthException.emailAlreadyExists() {
    return const AuthException('Пользователь с таким email уже существует');
  }

  factory AuthException.weakPassword() {
    return const AuthException('Пароль слишком слабый');
  }
}

/// Исключение для работы с записями
class AppointmentException extends AppException {
  const AppointmentException(
    super.message, {
    super.code,
    super.originalError,
  });

  factory AppointmentException.slotNotAvailable() {
    return const AppointmentException('Это время уже занято другим клиентом');
  }

  factory AppointmentException.notFound() {
    return const AppointmentException('Запись не найдена');
  }

  factory AppointmentException.cannotCancelCompleted() {
    return const AppointmentException('Нельзя отменить завершенную запись');
  }

  factory AppointmentException.alreadyCancelled() {
    return const AppointmentException('Запись уже отменена');
  }
}

/// Исключение для работы с профилем
class ProfileException extends AppException {
  const ProfileException(
    super.message, {
    super.code,
    super.originalError,
  });

  factory ProfileException.notFound() {
    return const ProfileException('Профиль не найден');
  }

  factory ProfileException.updateFailed() {
    return const ProfileException('Не удалось обновить профиль');
  }
}

/// Исключение для работы с сетью
class NetworkException extends AppException {
  const NetworkException(
    super.message, {
    super.code,
    super.originalError,
  });

  factory NetworkException.noConnection() {
    return const NetworkException('Нет подключения к интернету');
  }

  factory NetworkException.timeout() {
    return const NetworkException('Превышено время ожидания');
  }

  factory NetworkException.serverError() {
    return const NetworkException('Ошибка сервера');
  }
}

/// Исключение для работы с данными
class DataException extends AppException {
  const DataException(
    super.message, {
    super.code,
    super.originalError,
  });

  factory DataException.invalidData() {
    return const DataException('Некорректные данные');
  }

  factory DataException.notFound() {
    return const DataException('Данные не найдены');
  }
}

/// Исключение для работы с ролями
class RoleException extends AppException {
  const RoleException(
    super.message, {
    super.code,
    super.originalError,
  });

  factory RoleException.unknown() {
    return const RoleException('Роль пользователя не определена');
  }

  factory RoleException.unauthorized() {
    return const RoleException('Недостаточно прав доступа');
  }
}

