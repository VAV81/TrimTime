class PhoneUtils {
  /// Создает временный email из номера телефона
  /// Формат: phone_<нормализованный_телефон>@trimtime.local
  static String createTempEmail(String phone) {
    final normalizedPhone = normalizePhone(phone);
    return 'phone_$normalizedPhone@trimtime.local';
  }

  /// Возвращает канонический полный номер (11 цифр, всегда начинается с 7),
  /// либо null, если номер еще не полный.
  static String? toCanonicalPhoneIfComplete(String phone) {
    final digits = phone.replaceAll(RegExp(r'[^\d]'), '');

    if (digits.length == 11) {
      if (digits.startsWith('8')) {
        return '7${digits.substring(1)}';
      }
      if (digits.startsWith('7')) {
        return digits;
      }
      return null;
    }

    // 10 цифр без префикса считаем полным номером только если это не "почти +7/8..."
    if (digits.length == 10 && !digits.startsWith('7') && !digits.startsWith('8')) {
      return '7$digits';
    }

    return null;
  }

  /// Нормализует номер телефона к единому виду:
  /// - 8XXXXXXXXXX -> 7XXXXXXXXXX
  /// - +7XXXXXXXXXX / 7XXXXXXXXXX -> 7XXXXXXXXXX
  /// - XXXXXXXXXX -> 7XXXXXXXXXX
  static String normalizePhone(String phone) {
    final canonical = toCanonicalPhoneIfComplete(phone);
    if (canonical != null) return canonical;
    return phone.replaceAll(RegExp(r'[^\d]'), '');
  }

  /// Форматирует номер телефона для отображения
  static String formatPhone(String phone) {
    final canonical = toCanonicalPhoneIfComplete(phone);
    if (canonical != null) {
      return '+7 (${canonical.substring(1, 4)}) ${canonical.substring(4, 7)}-${canonical.substring(7, 9)}-${canonical.substring(9)}';
    }
    return phone;
  }
}

