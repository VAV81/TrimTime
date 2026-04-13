import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/barber.dart';
import '../models/appointment.dart';
import '../models/client.dart';
import '../models/dependent_client.dart';
import '../models/blocked_time_slot.dart';
import '../exceptions/app_exceptions.dart';
import '../exceptions/exception_handler.dart';
import '../utils/phone_utils.dart';

class SupabaseService {
  final SupabaseClient client;

  SupabaseService(this.client);

  Future<List<Barber>> getBarbers() async {
    final response = await client.from('barbers').select();
    return (response as List)
        .map((data) => Barber.fromMap(Map<String, dynamic>.from(data)))
        .toList();
  }

  /// Серверная пагинация мастеров для экрана "Наши мастера".
  Future<List<Barber>> getBarbersPage({
    required int page,
    int pageSize = 10,
  }) async {
    final from = page * pageSize;
    final to = from + pageSize - 1;
    final response =
        await client.from('barbers').select().order('name').range(from, to);
    return (response as List)
        .map((data) => Barber.fromMap(Map<String, dynamic>.from(data)))
        .toList();
  }

  Future<void> createAppointment(
    String clientId,
    String barberId,
    DateTime dateTime, {
    String? service,
    String? dependentClientId,
    String? clientName,
  }) async {
    try {
      // Сначала проверяем доступность слота
      final isAvailable = await client.rpc(
        'check_slot_availability',
        params: {
          'p_barber_id': barberId,
          'p_date_time': dateTime.toIso8601String(),
        },
      );

      if (isAvailable != true) {
        throw AppointmentException.slotNotAvailable();
      }

      // Если слот доступен, создаем запись
      await client.from('appointments').insert({
        'client_id': clientId,
        'barber_id': barberId,
        'date_time': dateTime.toIso8601String(),
        'status': 'scheduled',
        if (service != null && service.isNotEmpty) 'service': service,
        if (dependentClientId != null) 'dependent_client_id': dependentClientId,
        if (clientName != null) 'client_name': clientName,
      });
    } catch (e) {
      // Если ошибка связана с уникальным ограничением
      if (e.toString().contains('unique_active_appointments') ||
          e.toString().contains('duplicate key')) {
        throw AppointmentException.slotNotAvailable();
      }
      throw ExceptionHandler.handle(e);
    }
  }

  Future<List<Appointment>> getAppointmentsForClient(String clientId) async {
    final response = await client
        .from('appointments')
        .select()
        .eq('client_id', clientId)
        .order('date_time', ascending: true);
    return (response as List)
        .map((data) => Appointment.fromMap(Map<String, dynamic>.from(data)))
        .toList();
  }

  Future<void> cancelAppointment(String appointmentId) async {
    try {
      // Проверяем текущий статус записи перед отменой
      final appointmentData =
          await client
              .from('appointments')
              .select('status')
              .eq('id', appointmentId)
              .maybeSingle();

      if (appointmentData == null) {
        throw AppointmentException.notFound();
      }

      final currentStatus = appointmentData['status'] as String?;

      // Можно отменить только активные записи
      if (currentStatus == 'completed') {
        throw AppointmentException.cannotCancelCompleted();
      }

      if (currentStatus == 'cancelled') {
        throw AppointmentException.alreadyCancelled();
      }

      // Обновляем статус на 'cancelled'
      await updateAppointmentStatus(appointmentId, 'cancelled');
    } catch (e) {
      throw ExceptionHandler.handle(e);
    }
  }

  // --- Профиль клиента ---
  Future<Map<String, dynamic>?> getClientProfile(String userId) async {
    try {
      final res =
          await client.from('clients').select().eq('id', userId).maybeSingle();
      return res;
    } catch (e) {
      throw ExceptionHandler.handle(e);
    }
  }

  Future<void> updateClientProfile(
    String userId,
    String name,
    String phone, {
    String? avatarUrl,
  }) async {
    try {
      // Получаем текущий профиль для проверки изменения телефона
      final currentProfile = await getClientProfile(userId);
      final currentPhone = currentProfile?['phone'] as String?;
      
      // Нормализуем телефоны для сравнения (убираем все нецифровые символы)
      final normalizedCurrentPhone = currentPhone?.replaceAll(RegExp(r'[^\d]'), '');
      final normalizedNewPhone = phone.replaceAll(RegExp(r'[^\d]'), '');
      
      // Получаем текущий email из Auth для проверки соответствия
      final currentAuthUser = client.auth.currentUser;
      final currentAuthEmail = currentAuthUser?.email;
      final expectedEmail = PhoneUtils.createTempEmail(phone);
      
      // Обновляем email в Auth если:
      // 1. Телефон изменился, ИЛИ
      // 2. Текущий email в Auth не соответствует ожидаемому email из телефона
      final shouldUpdateEmail = (normalizedCurrentPhone != null && 
          normalizedCurrentPhone.isNotEmpty &&
          normalizedCurrentPhone != normalizedNewPhone) ||
          (currentAuthEmail != null && currentAuthEmail != expectedEmail);
      
      if (shouldUpdateEmail) {
        print('DEBUG: Updating email from phone: $phone -> $expectedEmail');
        print('DEBUG: Current Auth email: $currentAuthEmail');
        
        try {
          // Пытаемся обновить через RPC функцию (если она настроена)
          try {
            await client.rpc('update_user_email', params: {'new_email': expectedEmail});
            print('DEBUG: Email updated via RPC function');
            
            // Обновляем сессию для получения нового email
            await client.auth.refreshSession();
            final refreshedUser = client.auth.currentUser;
            final refreshedEmail = refreshedUser?.email;
            print('DEBUG: After RPC update and refresh - User email: $refreshedEmail');
            
            if (refreshedEmail == expectedEmail) {
              print('DEBUG: Email updated successfully via RPC');
            } else {
              print('DEBUG: WARNING - Email still not updated after RPC. Trying standard update...');
              throw Exception('RPC update did not work, trying standard method');
            }
          } catch (rpcError) {
            print('DEBUG: RPC function not available or failed: $rpcError');
            print('DEBUG: Falling back to standard updateUser method...');
            
            // Fallback: стандартный метод (может требовать подтверждения)
            final response = await client.auth.updateUser(
              UserAttributes(email: expectedEmail),
            );
            
            // Проверяем, действительно ли email обновился
            final updatedUser = response.user;
            final updatedEmail = updatedUser?.email;
            print('DEBUG: Response user email after update: $updatedEmail');
            
            if (updatedEmail != expectedEmail) {
              print('DEBUG: WARNING - Email was not updated via standard method!');
              print('DEBUG: Email update requires confirmation. Please set up RPC function.');
            } else {
              print('DEBUG: Email updated successfully in Auth');
            }
          }
        } catch (authError) {
          print('DEBUG: Error updating email in Auth: $authError');
          print('DEBUG: Error details: ${authError.toString()}');
          // Продолжаем обновление профиля даже если обновление email не удалось
          // Но логируем ошибку для отладки
        }
      } else {
        print('DEBUG: Phone unchanged and email matches, skipping email update');
        print('DEBUG: Current phone: $normalizedCurrentPhone, New phone: $normalizedNewPhone');
        print('DEBUG: Current Auth email: $currentAuthEmail, Expected: $expectedEmail');
      }
      
      // Обновляем профиль в базе данных
      await client
          .from('clients')
          .update({
            'name': name,
            'phone': phone,
            if (avatarUrl != null) 'avatar_url': avatarUrl,
          })
          .eq('id', userId);
    } catch (e) {
      throw ExceptionHandler.handle(e);
    }
  }

  // --- Профиль мастера ---
  Future<Map<String, dynamic>?> getBarberProfile(String userId) async {
    try {
      final res =
          await client.from('barbers').select().eq('id', userId).maybeSingle();
      return res;
    } catch (e) {
      throw ExceptionHandler.handle(e);
    }
  }

  Future<void> updateBarberProfile(
    String userId,
    String name,
    String phone, {
    String? avatarUrl,
  }) async {
    try {
      // Получаем текущий профиль для проверки изменения телефона
      final currentProfile = await getBarberProfile(userId);
      final currentPhone = currentProfile?['phone'] as String?;
      
      // Нормализуем телефоны для сравнения (убираем все нецифровые символы)
      final normalizedCurrentPhone = currentPhone?.replaceAll(RegExp(r'[^\d]'), '');
      final normalizedNewPhone = phone.replaceAll(RegExp(r'[^\d]'), '');
      
      // Получаем текущий email из Auth для проверки соответствия
      final currentAuthUser = client.auth.currentUser;
      final currentAuthEmail = currentAuthUser?.email;
      final expectedEmail = PhoneUtils.createTempEmail(phone);
      
      // Обновляем email в Auth если:
      // 1. Телефон изменился, ИЛИ
      // 2. Текущий email в Auth не соответствует ожидаемому email из телефона
      final shouldUpdateEmail = (normalizedCurrentPhone != null && 
          normalizedCurrentPhone.isNotEmpty &&
          normalizedCurrentPhone != normalizedNewPhone) ||
          (currentAuthEmail != null && currentAuthEmail != expectedEmail);
      
      if (shouldUpdateEmail) {
        print('DEBUG: Updating email from phone: $phone -> $expectedEmail');
        print('DEBUG: Current Auth email: $currentAuthEmail');
        
        try {
          // Пытаемся обновить через RPC функцию (если она настроена)
          try {
            await client.rpc('update_user_email', params: {'new_email': expectedEmail});
            print('DEBUG: Email updated via RPC function');
            
            // Обновляем сессию для получения нового email
            await client.auth.refreshSession();
            final refreshedUser = client.auth.currentUser;
            final refreshedEmail = refreshedUser?.email;
            print('DEBUG: After RPC update and refresh - User email: $refreshedEmail');
            
            if (refreshedEmail == expectedEmail) {
              print('DEBUG: Email updated successfully via RPC');
            } else {
              print('DEBUG: WARNING - Email still not updated after RPC. Trying standard update...');
              throw Exception('RPC update did not work, trying standard method');
            }
          } catch (rpcError) {
            print('DEBUG: RPC function not available or failed: $rpcError');
            print('DEBUG: Falling back to standard updateUser method...');
            
            // Fallback: стандартный метод (может требовать подтверждения)
            final response = await client.auth.updateUser(
              UserAttributes(email: expectedEmail),
            );
            
            // Проверяем, действительно ли email обновился
            final updatedUser = response.user;
            final updatedEmail = updatedUser?.email;
            print('DEBUG: Response user email after update: $updatedEmail');
            
            if (updatedEmail != expectedEmail) {
              print('DEBUG: WARNING - Email was not updated via standard method!');
              print('DEBUG: Email update requires confirmation. Please set up RPC function.');
            } else {
              print('DEBUG: Email updated successfully in Auth');
            }
          }
        } catch (authError) {
          print('DEBUG: Error updating email in Auth: $authError');
          print('DEBUG: Error details: ${authError.toString()}');
          // Продолжаем обновление профиля даже если обновление email не удалось
          // Но логируем ошибку для отладки
        }
      } else {
        print('DEBUG: Phone unchanged and email matches, skipping email update');
        print('DEBUG: Current phone: $normalizedCurrentPhone, New phone: $normalizedNewPhone');
        print('DEBUG: Current Auth email: $currentAuthEmail, Expected: $expectedEmail');
      }
      
      // Обновляем профиль в базе данных
      await client
          .from('barbers')
          .update({
            'name': name,
            'phone': phone,
            if (avatarUrl != null) 'avatar_url': avatarUrl,
          })
          .eq('id', userId);
    } catch (e) {
      throw ExceptionHandler.handle(e);
    }
  }

  // --- Услуги мастера ---
  Future<List<Map<String, dynamic>>> getBarberServices(String barberId) async {
    final res = await client
        .from('services')
        .select()
        .eq('barber_id', barberId);
    return (res as List).map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<void> addBarberService(String barberId, String name, int price) async {
    await client.from('services').insert({
      'barber_id': barberId,
      'name': name,
      'price': price,
    });
  }

  Future<void> updateBarberService(
    String serviceId,
    String name,
    int price,
  ) async {
    await client
        .from('services')
        .update({'name': name, 'price': price})
        .eq('id', serviceId);
  }

  Future<void> deleteBarberService(String serviceId) async {
    await client.from('services').delete().eq('id', serviceId);
  }

  // --- Создание профилей пользователей ---
  Future<void> createClientProfile(
    String userId,
    String? email,
    String name,
    String phone,
  ) async {
    try {
      print('DEBUG: Creating client profile for userId: $userId'); // Отладка
      final result = await client.from('clients').insert({
        'id': userId,
        'name': name,
        'phone': phone,
        'email': email,
      });
      print('DEBUG: Client profile insert result: $result'); // Отладка
    } catch (e) {
      print('DEBUG: Error creating client profile: $e'); // Отладка
      rethrow;
    }
  }

  Future<void> createBarberProfile(
    String userId,
    String? email,
    String name,
    String phone,
  ) async {
    try {
      print('DEBUG: Creating barber profile for userId: $userId'); // Отладка
      final result = await client.from('barbers').insert({
        'id': userId,
        'name': name,
        'phone': phone,
        'email': email,
      });
      print('DEBUG: Barber profile insert result: $result'); // Отладка
    } catch (e) {
      print('DEBUG: Error creating barber profile: $e'); // Отладка
      rethrow;
    }
  }

  // --- Проверка роли пользователя (устаревший метод, оставлен для совместимости) ---
  Future<String?> getUserRoleById(String userId) async {
    try {
      // Используем RPC функцию
      final response = await client.rpc(
        'get_user_role',
        params: {'user_id': userId},
      );
      final role = response as String?;
      return role == 'unknown' ? null : role;
    } catch (e) {
      // Fallback на прямые запросы если RPC не работает
      try {
        final barberRes =
            await client
                .from('barbers')
                .select()
                .eq('id', userId)
                .maybeSingle();
        if (barberRes != null) return 'barber';

        final clientRes =
            await client
                .from('clients')
                .select()
                .eq('id', userId)
                .maybeSingle();
        if (clientRes != null) return 'client';
      } catch (_) {}

      return null;
    }
  }

  // --- Проверка роли администратора (устаревший метод) ---
  Future<bool> isAdminById(String userId) async {
    try {
      // Простая проверка: администратор - это мастер с определенным email
      final barberRes =
          await client.from('barbers').select().eq('id', userId).maybeSingle();
      if (barberRes != null) {
        final email = barberRes['email'] as String?;
        // Можно настроить список админов или использовать специальное поле в БД
        return email?.contains('admin') == true ||
            email == 'admin@trimtime.com';
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  // Методы для работы с ролями
  Future<String> getUserRole() async {
    try {
      final userId = client.auth.currentUser?.id;
      if (userId == null) return 'unknown';

      final response = await client.rpc(
        'get_user_role',
        params: {'user_id': userId},
      );

      return response as String? ?? 'unknown';
    } catch (e) {
      throw ExceptionHandler.handle(e);
    }
  }

  Future<bool> isBarber() async {
    final role = await getUserRole();
    return role == 'barber';
  }

  Future<bool> isClient() async {
    final role = await getUserRole();
    return role == 'client';
  }

  // Получить клиентов для мастера (только своих)
  Future<List<Client>> getClientsForBarber() async {
    try {
      final userId = client.auth.currentUser?.id;
      if (userId == null) throw Exception('Пользователь не авторизован');

      // Получаем все записи мастера
      final appointmentsResponse = await client
          .from('appointments')
          .select('client_id')
          .eq('barber_id', userId);

      // Извлекаем уникальные ID клиентов
      final clientIds =
          (appointmentsResponse as List)
              .map((apt) => apt['client_id'] as String)
              .toSet()
              .toList();

      if (clientIds.isEmpty) return [];

      // Получаем данные клиентов
      final clientsResponse = await client
          .from('clients')
          .select('*')
          .inFilter('id', clientIds);

      return (clientsResponse as List)
          .map((data) => Client.fromMap(Map<String, dynamic>.from(data)))
          .toList();
    } catch (e) {
      print('DEBUG: Error getting clients for barber: $e');
      return [];
    }
  }

  // Получить записи для мастера (только свои)
  Future<List<Appointment>> getAppointmentsForBarber() async {
    try {
      final userId = client.auth.currentUser?.id;
      if (userId == null) throw Exception('Пользователь не авторизован');

      final response = await client
          .from('appointments')
          .select('*')
          .eq('barber_id', userId)
          .order('date_time');

      return (response as List)
          .map((data) => Appointment.fromMap(Map<String, dynamic>.from(data)))
          .toList();
    } catch (e) {
      print('DEBUG: Error getting appointments for barber: $e');
      return [];
    }
  }

  // Получить ВСЕ записи для конкретного мастера в определенную дату
  // Используется клиентами для проверки занятых слотов
  Future<List<Appointment>> getAllAppointmentsForBarberOnDate(
    String barberId,
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      final response = await client
          .from('appointments')
          .select('*')
          .eq('barber_id', barberId)
          .gte('date_time', startDate.toIso8601String())
          .lt('date_time', endDate.toIso8601String())
          .order('date_time');

      return (response as List)
          .map((data) => Appointment.fromMap(Map<String, dynamic>.from(data)))
          .toList();
    } catch (e) {
      print('DEBUG: Error getting all appointments for barber $barberId: $e');
      return [];
    }
  }

  // Получить мастеров для клиента (всех доступных)
  Future<List<Barber>> getBarbersForClient() async {
    try {
      final response = await client.from('barbers').select('*');
      return (response as List)
          .map((data) => Barber.fromMap(Map<String, dynamic>.from(data)))
          .toList();
    } catch (e) {
      print('DEBUG: Error getting barbers for client: $e');
      return [];
    }
  }

  // --- Методы для работы с зависимыми клиентами ---

  // Получить всех зависимых клиентов
  Future<List<DependentClient>> getDependentClients(
    String parentClientId,
  ) async {
    try {
      final response = await client
          .from('dependent_clients')
          .select()
          .eq('parent_client_id', parentClientId)
          .order('name');

      return (response as List)
          .map(
            (data) => DependentClient.fromMap(Map<String, dynamic>.from(data)),
          )
          .toList();
    } catch (e) {
      print('DEBUG: Error getting dependent clients: $e');
      return [];
    }
  }

  // Создать зависимого клиента
  Future<void> createDependentClient({
    required String parentClientId,
    required String name,
    String? phone,
    String? relationship,
    String? notes,
  }) async {
    await client.from('dependent_clients').insert({
      'parent_client_id': parentClientId,
      'name': name,
      'phone': phone,
      'relationship': relationship,
      'notes': notes,
    });
  }

  // Обновить зависимого клиента
  Future<void> updateDependentClient(
    String id,
    String name,
    String? phone,
    String? relationship,
    String? notes,
  ) async {
    await client
        .from('dependent_clients')
        .update({
          'name': name,
          'phone': phone,
          'relationship': relationship,
          'notes': notes,
        })
        .eq('id', id);
  }

  // Удалить зависимого клиента
  Future<void> deleteDependentClient(String id) async {
    await client.from('dependent_clients').delete().eq('id', id);
  }

  // --- Методы для работы с заблокированными слотами ---

  // Получить заблокированные слоты мастера
  Future<List<BlockedTimeSlot>> getBlockedTimeSlots(
    String barberId,
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      final response = await client
          .from('blocked_time_slots')
          .select()
          .eq('barber_id', barberId)
          .gte('start_time', startDate.toIso8601String())
          .lte('end_time', endDate.toIso8601String())
          .order('start_time');

      return (response as List)
          .map(
            (data) => BlockedTimeSlot.fromMap(Map<String, dynamic>.from(data)),
          )
          .toList();
    } catch (e) {
      print('DEBUG: Error getting blocked time slots: $e');
      return [];
    }
  }

  // Создать заблокированный слот
  Future<void> createBlockedTimeSlot({
    required String barberId,
    required DateTime startTime,
    required DateTime endTime,
    String? reason,
    String? notes,
  }) async {
    await client.from('blocked_time_slots').insert({
      'barber_id': barberId,
      'start_time': startTime.toUtc().toIso8601String(),
      'end_time': endTime.toUtc().toIso8601String(),
      'reason': reason,
      'notes': notes,
    });
  }

  // Удалить заблокированный слот
  Future<void> deleteBlockedTimeSlot(String id) async {
    await client.from('blocked_time_slots').delete().eq('id', id);
  }

  // --- Методы для работы со статусами записей ---

  // Обновить статус записи
  Future<void> updateAppointmentStatus(
    String appointmentId,
    String status,
  ) async {
    await client
        .from('appointments')
        .update({'status': status})
        .eq('id', appointmentId);
  }

  // Отметить запись как завершенную
  Future<void> completeAppointment(String appointmentId) async {
    await updateAppointmentStatus(appointmentId, 'completed');
  }

  // Отметить запись как не пришел
  Future<void> markAppointmentAsNoShow(String appointmentId) async {
    await updateAppointmentStatus(appointmentId, 'no_show');
  }

  // --- Методы для работы с аватарами ---

  // Загрузить аватар в Storage
  Future<String> uploadAvatar(String userId, String role, Uint8List imageBytes, String fileExtension) async {
    try {
      final fileName = '${role}_${userId}_${DateTime.now().millisecondsSinceEpoch}.$fileExtension';
      // Не добавляем 'avatars/' в путь, так как bucket уже называется 'avatars'
      final filePath = fileName;

      // Удаляем старый аватар, если есть
      await _deleteOldAvatar(userId, role);

      // Загружаем новый аватар
      await client.storage.from('avatars').uploadBinary(
        filePath,
        imageBytes,
        fileOptions: const FileOptions(
          upsert: true,
          contentType: 'image/jpeg',
        ),
      );

      // Получаем публичный URL
      final url = client.storage.from('avatars').getPublicUrl(filePath);
      return url;
    } catch (e) {
      throw ExceptionHandler.handle(e);
    }
  }

  // Удалить старый аватар
  Future<void> _deleteOldAvatar(String userId, String role) async {
    try {
      // Получаем список файлов в корне bucket (не в подпапках)
      final files = await client.storage.from('avatars').list();
      for (final file in files) {
        // Проверяем имя файла (без пути)
        if (file.name.startsWith('${role}_${userId}_')) {
          await client.storage.from('avatars').remove([file.name]);
        }
      }
      
      // Также проверяем файлы в подпапке avatars (на случай старых файлов)
      try {
        final filesInSubfolder = await client.storage.from('avatars').list(path: 'avatars');
        for (final file in filesInSubfolder) {
          if (file.name.startsWith('${role}_${userId}_')) {
            await client.storage.from('avatars').remove(['avatars/${file.name}']);
          }
        }
      } catch (_) {
        // Игнорируем ошибки при проверке подпапки
      }
    } catch (e) {
      // Игнорируем ошибки при удалении старого аватара
      print('DEBUG: Error deleting old avatar: $e');
    }
  }

  // Получить URL аватара из профиля
  String? getAvatarUrl(Map<String, dynamic>? profile) {
    if (profile == null) return null;
    final avatarUrl = profile['avatar_url'] as String?;
    return avatarUrl?.isNotEmpty == true ? avatarUrl : null;
  }
}
