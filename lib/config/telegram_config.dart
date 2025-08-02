/// Конфигурация для Telegram бота
class TelegramConfig {
  /// Токен вашего Telegram бота
  /// Получить можно у @BotFather в Telegram
  ///
  /// Инструкция:
  /// 1. Найдите @BotFather в Telegram
  /// 2. Отправьте команду /newbot
  /// 3. Следуйте инструкциям для создания бота
  /// 4. Скопируйте полученный токен сюда
  static const String botToken =
      '8382678221:AAFGVnvULZ7BNuXC_2rxQ5nsOghGavxc6WA';

  /// Базовый URL для Telegram Bot API
  static const String baseUrl = 'https://api.telegram.org/bot$botToken';

  /// Проверяет, настроен ли бот
  static bool get isConfigured =>
      botToken != '8382678221:AAFGVnvULZ7BNuXC_2rxQ5nsOghGavxc6WA';
}
