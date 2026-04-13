class AuthErrorMapper {
  static String loginMessage(Object error) {
    final raw = error.toString();
    final normalized = raw.toLowerCase();

    if (_containsAny(normalized, const [
      'invalid login credentials',
      'invalid credentials',
      'invalid_grant',
      'wrong password',
      'invalid password',
      'bad credentials',
    ])) {
      return 'Неверный номер телефона или пароль.';
    }

    if (_containsAny(normalized, const [
      'user not found',
      'user_not_found',
      'email not found',
    ])) {
      return 'Пользователь с таким номером не найден.';
    }

    if (_containsAny(normalized, const [
      'password should be at least',
      'password is too short',
      'weak password',
      'too short',
    ])) {
      return 'Пароль слишком короткий. Минимум 6 символов.';
    }

    if (_containsAny(normalized, const [
      'phone',
      'invalid phone',
      'invalid format',
      'invalid input syntax',
    ])) {
      return 'Неверный номер телефона.';
    }

    if (_containsAny(normalized, const [
      'timeout',
      'timed out',
      'connection',
      'network',
      'socket',
    ])) {
      return 'Проблема с сетью. Проверьте интернет и повторите попытку.';
    }

    return 'Не удалось выполнить вход. Проверьте данные и попробуйте снова.';
  }

  static String registrationMessage(Object error) {
    final raw = error.toString();
    final normalized = raw.toLowerCase();

    if (_containsAny(normalized, const [
      'already registered',
      'already exists',
      'duplicate',
      'user already',
      'email already',
      'unique',
    ])) {
      return 'Пользователь с таким номером уже зарегистрирован.';
    }

    if (_containsAny(normalized, const [
      'password should be at least',
      'password is too short',
      'weak password',
      'too short',
    ])) {
      return 'Слишком короткий пароль. Минимум 6 символов.';
    }

    if (_containsAny(normalized, const [
      'phone',
      'invalid phone',
      'invalid format',
      'invalid input syntax',
    ])) {
      return 'Неверный номер телефона.';
    }

    if (_containsAny(normalized, const [
      'timeout',
      'timed out',
      'connection',
      'network',
      'socket',
    ])) {
      return 'Проблема с сетью. Проверьте интернет и повторите попытку.';
    }

    return 'Не удалось завершить регистрацию. Попробуйте снова.';
  }

  static String streamMessage(Object? error) {
    if (error == null) return 'Ошибка авторизации.';
    final normalized = error.toString().toLowerCase();
    if (_containsAny(normalized, const ['network', 'connection', 'timeout'])) {
      return 'Ошибка авторизации: проблемы с сетью.';
    }
    return 'Ошибка авторизации. Попробуйте снова.';
  }

  static bool _containsAny(String source, List<String> needles) {
    for (final needle in needles) {
      if (source.contains(needle)) return true;
    }
    return false;
  }
}
