import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/child.dart';
import '../models/schedule.dart';
import 'notification_service.dart';

class DatabaseService {
  final String uid;
  DatabaseService({required this.uid});

  final CollectionReference childrenCollection = FirebaseFirestore.instance
      .collection('children');
  final CollectionReference schedulesCollection = FirebaseFirestore.instance
      .collection('schedules');

  // Добавить ребенка
  Future addChild(
    String name,
    int age,
    String? diagnosis,
    String parentFirstName,
    String parentLastName,
    String parentPhone,
    String? telegramId,
  ) async {
    return await childrenCollection.add({
      'parentId': FirebaseAuth.instance.currentUser?.uid,
      'name': name,
      'age': age,
      'diagnosis': diagnosis,
      'parentFirstName': parentFirstName,
      'parentLastName': parentLastName,
      'parentPhone': parentPhone,
      'telegramId': telegramId,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // Получить список детей
  Stream<List<Child>> get children {
    return childrenCollection
        .where('parentId', isEqualTo: uid)
        .snapshots()
        .map(_childrenListFromSnapshot);
  }

  List<Child> _childrenListFromSnapshot(QuerySnapshot snapshot) {
    return snapshot.docs.map((doc) {
      return Child.fromMap(doc.data() as Map<String, dynamic>, doc.id);
    }).toList();
  }

  // Добавить занятие
  Future addSchedule(
    DateTime date,
    String time,
    String type,
    int maxParticipants,
  ) async {
    return await schedulesCollection.add({
      'date': date,
      'time': time,
      'type': type,
      'maxParticipants': maxParticipants,
      'participants': [],
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // Получить расписание
  Stream<List<Schedule>> get schedules {
    return schedulesCollection
        .orderBy('date')
        .snapshots()
        .map(_scheduleListFromSnapshot);
  }

  List<Schedule> _scheduleListFromSnapshot(QuerySnapshot snapshot) {
    return snapshot.docs.map((doc) {
      return Schedule.fromMap(doc.data() as Map<String, dynamic>, doc.id);
    }).toList();
  }

  // Проверяет, существует ли слот
  Future<bool> scheduleExists(String scheduleId) async {
    final DocumentSnapshot snapshot =
        await schedulesCollection.doc(scheduleId).get();
    return snapshot.exists;
  }

  // Создает слот (для автоматического создания при записи)
  Future<void> createSchedule(
    String scheduleId,
    DateTime date,
    String time,
    String type,
    int maxParticipants,
  ) async {
    await schedulesCollection.doc(scheduleId).set({
      'date': date,
      'time': time,
      'type': type,
      'maxParticipants': maxParticipants,
      'participants': [],
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // Улучшенный метод записи на занятие
  // Метод для отмены записи (улучшенная версия)
  Future<void> cancelBooking(String scheduleId, String participantId) async {
    try {
      // Проверяем существование документа
      final doc = await schedulesCollection.doc(scheduleId).get();
      if (!doc.exists) {
        throw Exception('Расписание не найдено');
      }

      // Проверяем формат participantId
      if (!participantId.contains('/')) {
        throw Exception('Неверный формат ID участника');
      }

      // Отменяем напоминание
      final parts = participantId.split('/');
      if (parts.length == 2) {
        final childId = parts[1];
        NotificationService.cancelReminder(scheduleId, childId);
      }

      // Удаляем участника
      await schedulesCollection.doc(scheduleId).update({
        'participants': FieldValue.arrayRemove([participantId]),
      });

      // Проверяем, остались ли участники
      final updatedDoc = await schedulesCollection.doc(scheduleId).get();
      final participants = List<String>.from(updatedDoc['participants'] ?? []);

      // Если участников нет - можно удалить слот (опционально)
      if (participants.isEmpty) {
        await schedulesCollection.doc(scheduleId).delete();
      }
    } catch (e) {
      throw Exception('Ошибка отмены записи: $e');
    }
  }

  // Улучшенный метод записи на занятие
  Future<void> bookSession(
    String scheduleId,
    String childId,
    DateTime date,
  ) async {
    try {
      if (childId.isEmpty || childId.contains('/')) {
        throw Exception('Неверный формат ID ребенка');
      }

      final participantId = '$uid/$childId';
      final doc = await schedulesCollection.doc(scheduleId).get();

      // Если документа нет - создаем новый слот
      if (!doc.exists) {
        await createSchedule(
          scheduleId,
          date,
          '${date.hour}:00',
          'individual',
          1,
        );
      } else {
        // Проверяем, не записан ли уже этот ребенок
        final currentParticipants = List<String>.from(
          doc['participants'] ?? [],
        );
        if (currentParticipants.contains(participantId)) {
          throw Exception('Этот ребенок уже записан');
        }
      }

      // Добавляем запись
      await schedulesCollection.doc(scheduleId).update({
        'participants': FieldValue.arrayUnion([participantId]),
      });

      // Планируем напоминание
      try {
        final childDoc = await childrenCollection.doc(childId).get();
        if (childDoc.exists) {
          final child = Child.fromMap(
            childDoc.data() as Map<String, dynamic>,
            childId,
          );
          final schedule = Schedule(
            id: scheduleId,
            date: date,
            time: '${date.hour}:00',
            type: 'individual',
            maxParticipants: 1,
            participants: [participantId],
          );

          await NotificationService.scheduleReminder(schedule, child);
        }
      } catch (e) {
        print('Ошибка планирования напоминания: $e');
        // Не прерываем выполнение, если не удалось запланировать напоминание
      }
    } catch (e) {
      throw Exception('Ошибка записи: $e');
    }
  }

  // Обновить данные ребенка
  Future<void> updateChild(
    String childId,
    String name,
    int age,
    String? diagnosis,
    String parentFirstName,
    String parentLastName,
    String parentPhone,
    String? telegramId,
  ) async {
    return await childrenCollection.doc(childId).update({
      'name': name,
      'age': age,
      'diagnosis': diagnosis,
      'parentFirstName': parentFirstName,
      'parentLastName': parentLastName,
      'parentPhone': parentPhone,
      'telegramId': telegramId,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Удалить ребенка
  Future<void> deleteChild(String childId) async {
    return await childrenCollection.doc(childId).delete();
  }
}
