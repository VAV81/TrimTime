import 'package:http/http.dart' as http;
import 'dart:convert';
import '../config/telegram_config.dart';

class TelegramService {
  static String get _baseUrl => TelegramConfig.baseUrl;

  /// Отправляет сообщение в Telegram
  /// [chatId] - ID чата (Telegram ID пользователя)
  /// [message] - текст сообщения
  static Future<bool> sendMessage(String chatId, String message) async {
    if (!TelegramConfig.isConfigured) {
      print(
        'Telegram бот не настроен. Установите токен в TelegramConfig.botToken',
      );
      return false;
    }

    try {
      final url = Uri.parse('$_baseUrl/sendMessage');
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'chat_id': chatId,
          'text': message,
          'parse_mode': 'HTML',
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['ok'] == true;
      } else {
        print('Ошибка отправки сообщения в Telegram: ${response.statusCode}');
        print('Ответ: ${response.body}');
        return false;
      }
    } catch (e) {
      print('Исключение при отправке сообщения в Telegram: $e');
      return false;
    }
  }

  /// Проверяет валидность Telegram ID
  /// [telegramId] - ID для проверки
  static bool isValidTelegramId(String telegramId) {
    if (telegramId.isEmpty) return false;

    // Telegram ID может быть числом или @username
    if (telegramId.startsWith('@')) {
      return telegramId.length > 1 &&
          RegExp(r'^@[a-zA-Z0-9_]+$').hasMatch(telegramId);
    }

    // Проверяем, что это число
    return int.tryParse(telegramId) != null;
  }

  /// Форматирует сообщение-напоминание о занятии
  /// [childName] - имя ребенка
  /// [dateTime] - дата и время занятия
  static String formatReminderMessage(String childName, DateTime dateTime) {
    final dateFormatter =
        '${dateTime.day.toString().padLeft(2, '0')}.${dateTime.month.toString().padLeft(2, '0')}.${dateTime.year}';
    final timeFormatter =
        '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';

    return '''
🔔 <b>Напоминание о занятии</b>

👶 <b>Ребенок:</b> $childName
📅 <b>Дата:</b> $dateFormatter
🕐 <b>Время:</b> $timeFormatter

📍 Занятие начнется через 2 часа.
Не забудьте подготовиться!

🏥 <i>Логопедический центр "ЛогоСфера"</i>
''';
  }

  /// Отправляет напоминание о занятии
  /// [telegramId] - Telegram ID родителя
  /// [childName] - имя ребенка
  /// [dateTime] - дата и время занятия
  static Future<bool> sendReminder(
    String telegramId,
    String childName,
    DateTime dateTime,
  ) async {
    if (!isValidTelegramId(telegramId)) {
      print('Невалидный Telegram ID: $telegramId');
      return false;
    }

    final message = formatReminderMessage(childName, dateTime);
    return await sendMessage(telegramId, message);
  }
}
