import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/child.dart';
import '../models/schedule.dart';
import 'telegram_service.dart';

class NotificationService {
  static final Map<String, Timer> _scheduledNotifications = {};
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Планирует напоминание для конкретного занятия
  /// [schedule] - расписание занятия
  /// [child] - данные ребенка
  static Future<void> scheduleReminder(Schedule schedule, Child child) async {
    // Проверяем, есть ли Telegram ID
    if (child.telegramId == null || child.telegramId!.isEmpty) {
      print('У ребенка ${child.name} не указан Telegram ID');
      return;
    }

    // Время напоминания - за 2 часа до занятия
    final reminderTime = schedule.date.subtract(const Duration(hours: 2));
    final now = DateTime.now();

    // Если время напоминания уже прошло, не планируем
    if (reminderTime.isBefore(now)) {
      print('Время напоминания для ${child.name} уже прошло');
      return;
    }

    // Уникальный ключ для напоминания
    final notificationKey = '${schedule.id}_${child.id}';

    // Отменяем предыдущее напоминание, если оно было
    _cancelScheduledNotification(notificationKey);

    // Планируем новое напоминание
    final delay = reminderTime.difference(now);
    final timer = Timer(delay, () async {
      await _sendReminder(child, schedule);
      _scheduledNotifications.remove(notificationKey);
    });

    _scheduledNotifications[notificationKey] = timer;

    print(
      'Напоминание запланировано для ${child.name} на ${reminderTime.toString()}',
    );
  }

  /// Отменяет запланированное напоминание
  /// [scheduleId] - ID расписания
  /// [childId] - ID ребенка
  static void cancelReminder(String scheduleId, String childId) {
    final notificationKey = '${scheduleId}_$childId';
    _cancelScheduledNotification(notificationKey);
  }

  /// Отменяет все напоминания для конкретного занятия
  /// [scheduleId] - ID расписания
  static void cancelAllRemindersForSchedule(String scheduleId) {
    final keysToRemove =
        _scheduledNotifications.keys
            .where((key) => key.startsWith('${scheduleId}_'))
            .toList();

    for (final key in keysToRemove) {
      _cancelScheduledNotification(key);
    }
  }

  /// Планирует напоминания для всех будущих занятий
  static Future<void> scheduleAllFutureReminders() async {
    try {
      final now = DateTime.now();

      // Получаем все будущие занятия
      final schedulesSnapshot =
          await _firestore
              .collection('schedules')
              .where('date', isGreaterThan: now)
              .get();

      // Получаем всех детей
      final childrenSnapshot = await _firestore.collection('children').get();

      final children =
          childrenSnapshot.docs
              .map((doc) => Child.fromMap(doc.data(), doc.id))
              .toList();

      // Планируем напоминания для каждого занятия
      for (final scheduleDoc in schedulesSnapshot.docs) {
        final schedule = Schedule.fromMap(scheduleDoc.data(), scheduleDoc.id);

        // Проходим по всем участникам занятия
        for (final participantId in schedule.participants) {
          final parts = participantId.split('/');
          if (parts.length == 2) {
            final childId = parts[1];
            final child = children.firstWhere(
              (c) => c.id == childId,
              orElse:
                  () => Child(
                    id: '',
                    name: '',
                    age: 0,
                    parentId: '',
                    parentFirstName: '',
                    parentLastName: '',
                    parentPhone: '',
                    telegramId: null,
                  ),
            );

            if (child.id.isNotEmpty) {
              await scheduleReminder(schedule, child);
            }
          }
        }
      }
    } catch (e) {
      print('Ошибка при планировании напоминаний: $e');
    }
  }

  /// Отправляет напоминание
  static Future<void> _sendReminder(Child child, Schedule schedule) async {
    try {
      final success = await TelegramService.sendReminder(
        child.telegramId!,
        child.name,
        schedule.date,
      );

      if (success) {
        print('Напоминание отправлено для ${child.name}');
      } else {
        print('Не удалось отправить напоминание для ${child.name}');
      }
    } catch (e) {
      print('Ошибка отправки напоминания для ${child.name}: $e');
    }
  }

  /// Отменяет запланированное напоминание по ключу
  static void _cancelScheduledNotification(String key) {
    final timer = _scheduledNotifications.remove(key);
    timer?.cancel();
  }

  /// Очищает все запланированные напоминания
  static void cancelAllNotifications() {
    for (final timer in _scheduledNotifications.values) {
      timer.cancel();
    }
    _scheduledNotifications.clear();
  }
}
