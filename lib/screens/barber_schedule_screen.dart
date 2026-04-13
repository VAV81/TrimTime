import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/supabase_service.dart';
import '../providers/auth_provider.dart';
import '../models/appointment.dart';
import '../models/blocked_time_slot.dart';
import '../models/client.dart';
import 'profile_screen.dart';
import 'auth/auth_wrapper.dart';

class BarberScheduleScreen extends StatefulWidget {
  const BarberScheduleScreen({super.key});

  @override
  State<BarberScheduleScreen> createState() => _BarberScheduleScreenState();
}

class _BarberScheduleScreenState extends State<BarberScheduleScreen> {
  DateTime _selectedDate = DateTime.now();
  List<Appointment> _appointments = [];
  List<BlockedTimeSlot> _blockedSlots = [];
  Map<String, Client> _clientsCache = {};
  List<_TimeSlotItem> _timeSlots = [];
  bool _isLoading = false;
  int _loadVersion = 0;

  static const int workStartHour = 9;
  static const int workEndHour = 20;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isLoading && _appointments.isEmpty) {
      _loadScheduleData();
    }
  }

  Future<void> _loadScheduleData() async {
    final requestVersion = ++_loadVersion;
    setState(() => _isLoading = true);
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final barberId = authProvider.user?.id;
      if (barberId == null) {
        if (!mounted || requestVersion != _loadVersion) return;
        setState(() => _isLoading = false);
        return;
      }

      final supabase = SupabaseService(Supabase.instance.client);

      // Загружаем записи на выбранную дату
      final startOfDay = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
      );
      final endOfDay = startOfDay.add(const Duration(days: 1));

      final result = await Future.wait([
        supabase.getAllAppointmentsForBarberOnDate(barberId, startOfDay, endOfDay),
        supabase.getBlockedTimeSlots(barberId, startOfDay, endOfDay),
      ]);
      if (!mounted || requestVersion != _loadVersion) return;

      final appointments =
          (result[0] as List<Appointment>).where((apt) => !apt.isCancelled).toList();
      final blockedSlots = result[1] as List<BlockedTimeSlot>;
      final clientsCache = await _loadClients(supabase, appointments);
      if (!mounted || requestVersion != _loadVersion) return;

      final slots = _buildTimeSlots(
        appointments: appointments,
        blockedSlots: blockedSlots,
        selectedDate: _selectedDate,
      );
      setState(() {
        _appointments = appointments;
        _blockedSlots = blockedSlots;
        _clientsCache = clientsCache;
        _timeSlots = slots;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted && requestVersion == _loadVersion) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<Map<String, Client>> _loadClients(
    SupabaseService supabase,
    List<Appointment> appointments,
  ) async {
    final cache = Map<String, Client>.from(_clientsCache);
    final missingIds =
        appointments
            .map((apt) => apt.clientId)
            .where((id) => !cache.containsKey(id))
            .toSet()
            .toList();

    if (missingIds.isEmpty) return cache;

    final results = await Future.wait(
      missingIds.map((clientId) async {
        try {
          final clientData = await supabase.getClientProfile(clientId);
          if (clientData == null) return null;
          return MapEntry(clientId, Client.fromMap(clientData));
        } catch (_) {
          return null;
        }
      }),
    );

    for (final entry in results) {
      if (entry != null) {
        cache[entry.key] = entry.value;
      }
    }
    return cache;
  }

  List<_TimeSlotItem> _buildTimeSlots({
    required List<Appointment> appointments,
    required List<BlockedTimeSlot> blockedSlots,
    required DateTime selectedDate,
  }) {
    final slots = <_TimeSlotItem>[];
    final now = DateTime.now();
    final appointmentsBySlot = <int, Appointment>{};
    for (final apt in appointments) {
      appointmentsBySlot[apt.dateTime.hour * 60 + apt.dateTime.minute] = apt;
    }

    for (int hour = workStartHour; hour < workEndHour; hour++) {
      for (int minute = 0; minute < 60; minute += 15) {
        final slotTime = DateTime(
          selectedDate.year,
          selectedDate.month,
          selectedDate.day,
          hour,
          minute,
        );

        // Пропускаем прошедшее время
        if (slotTime.isBefore(now)) continue;

        final appointment = appointmentsBySlot[hour * 60 + minute];

        // Проверяем, заблокирован ли слот
        final isBlocked = blockedSlots.any((blocked) {
          final slotStart = slotTime;
          final slotEnd = slotTime.add(const Duration(minutes: 15));
          return slotStart.isBefore(blocked.endTime) &&
              slotEnd.isAfter(blocked.startTime);
        });

        slots.add(
          _TimeSlotItem(
            time: slotTime,
            appointment: appointment,
            isBlocked: isBlocked,
          ),
        );
      }
    }

    return slots;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Мое расписание',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.indigo,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadScheduleData,
            tooltip: 'Обновить',
          ),
          IconButton(
            icon: const Icon(Icons.person),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ProfileScreen(),
                ),
              );
            },
            tooltip: 'Профиль',
          ),
          IconButton(
            icon: const Icon(Icons.exit_to_app),
            onPressed: () async {
              final authProvider = Provider.of<AuthProvider>(context, listen: false);
              await authProvider.signOut();
              if (context.mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const AuthWrapper()),
                  (route) => false,
                );
              }
            },
            tooltip: 'Выход',
          ),
        ],
      ),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                children: [
                  _buildDateSelector(),
                  _buildLegend(),
                  Expanded(child: _buildScheduleList()),
                ],
              ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showBlockTimeDialog,
        backgroundColor: Colors.indigo,
        child: const Icon(Icons.block, color: Colors.white),
        tooltip: 'Закрыть время',
      ),
    );
  }

  Widget _buildDateSelector() {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios),
            onPressed: () {
              setState(() {
                _selectedDate = _selectedDate.subtract(const Duration(days: 1));
              });
              _loadScheduleData();
            },
          ),
          InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedDate,
                firstDate: DateTime.now().subtract(const Duration(days: 30)),
                lastDate: DateTime.now().add(const Duration(days: 90)),
              );
              if (picked != null) {
                setState(() => _selectedDate = picked);
                _loadScheduleData();
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.indigo.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                DateFormat('d MMMM yyyy', 'ru').format(_selectedDate),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward_ios),
            onPressed: () {
              setState(() {
                _selectedDate = _selectedDate.add(const Duration(days: 1));
              });
              _loadScheduleData();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLegend() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          _buildLegendItem(Colors.green.shade100, 'Предст.'),
          _buildLegendItem(Colors.grey.shade300, 'Заверш.'),
          _buildLegendItem(Colors.orange.shade100, 'Закрыто'),
          _buildLegendItem(Colors.white, 'Свободно'),
        ],
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            border: Border.all(color: Colors.grey.shade400),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
        ),
      ],
    );
  }

  Widget _buildScheduleList() {
    if (_timeSlots.isEmpty) {
      return const Center(child: Text('Нет доступных слотов на эту дату'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _timeSlots.length,
      itemBuilder: (context, index) => _buildSlotCard(_timeSlots[index]),
    );
  }

  Widget _buildSlotCard(_TimeSlotItem slot) {
    Color bgColor;
    Widget? content;
    VoidCallback? onTap;

    if (slot.isBlocked) {
      bgColor = Colors.orange.shade100;
      content = Row(
        children: [
          const Icon(Icons.block, color: Colors.orange),
          const SizedBox(width: 8),
          const Text('Закрыто', style: TextStyle(fontWeight: FontWeight.bold)),
        ],
      );
      onTap = () => _showUnblockDialog(slot.time);
    } else if (slot.appointment != null) {
      final apt = slot.appointment!;
      final client = _clientsCache[apt.clientId];
      final clientName = apt.clientName ?? client?.name ?? 'Неизвестный клиент';

      if (apt.isCompleted) {
        bgColor = Colors.grey.shade300;
      } else {
        bgColor = Colors.green.shade100;
      }

      content = Row(
        children: [
          Icon(
            apt.isCompleted ? Icons.check_circle : Icons.person,
            color:
                apt.isCompleted ? Colors.grey.shade700 : Colors.green.shade700,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  clientName,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                if (apt.service != null && apt.service!.trim().isNotEmpty)
                  Text(
                    apt.service!,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                if (client?.phone case final phone?)
                  Text(
                    phone,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
              ],
            ),
          ),
          if (apt.isScheduled)
            IconButton(
              icon: Icon(Icons.more_vert, color: Colors.grey.shade600),
              onPressed: () => _showAppointmentActionDialog(apt),
              tooltip: 'Действия',
            ),
        ],
      );
      onTap = null;
    } else {
      bgColor = Colors.white;
      content = Row(
        children: [
          Icon(Icons.schedule, color: Colors.grey.shade500),
          const SizedBox(width: 8),
          const Text('Свободно', style: TextStyle(color: Colors.grey)),
        ],
      );
      onTap = null;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: bgColor,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              SizedBox(
                width: 60,
                child: Text(
                  '${slot.time.hour}:${slot.time.minute.toString().padLeft(2, '0')}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(child: content),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showBlockTimeDialog() async {
    TimeOfDay? startTime;
    TimeOfDay? endTime;
    String reason = 'break';

    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, setState) => AlertDialog(
                  title: const Text('Закрыть время'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        title: const Text('Начало'),
                        subtitle: Text(
                          startTime?.format(context) ?? 'Не выбрано',
                        ),
                        trailing: const Icon(Icons.access_time),
                        onTap: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: const TimeOfDay(hour: 9, minute: 0),
                          );
                          if (picked != null)
                            setState(() => startTime = picked);
                        },
                      ),
                      ListTile(
                        title: const Text('Конец'),
                        subtitle: Text(
                          endTime?.format(context) ?? 'Не выбрано',
                        ),
                        trailing: const Icon(Icons.access_time),
                        onTap: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: const TimeOfDay(hour: 10, minute: 0),
                          );
                          if (picked != null) setState(() => endTime = picked);
                        },
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        value: reason,
                        decoration: const InputDecoration(
                          labelText: 'Причина',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'break',
                            child: Text('Перерыв'),
                          ),
                          DropdownMenuItem(value: 'lunch', child: Text('Обед')),
                          DropdownMenuItem(
                            value: 'dayoff',
                            child: Text('Выходной'),
                          ),
                          DropdownMenuItem(
                            value: 'other',
                            child: Text('Другое'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) setState(() => reason = value);
                        },
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Отмена'),
                    ),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.indigo,
                      ),
                      child: const Text(
                        'Закрыть',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
          ),
    );

    if (confirmed == true && startTime != null && endTime != null) {
      try {
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        final barberId = authProvider.user?.id;
        if (barberId == null) return;

        final supabase = SupabaseService(Supabase.instance.client);

        final start = DateTime(
          _selectedDate.year,
          _selectedDate.month,
          _selectedDate.day,
          startTime!.hour,
          startTime!.minute,
        );

        final end = DateTime(
          _selectedDate.year,
          _selectedDate.month,
          _selectedDate.day,
          endTime!.hour,
          endTime!.minute,
        );

        await supabase.createBlockedTimeSlot(
          barberId: barberId,
          startTime: start,
          endTime: end,
          reason: reason,
        );

        await _loadScheduleData();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Время закрыто'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Ошибка: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  Future<void> _showUnblockDialog(DateTime slotTime) async {
    final blockedList = _blockedSlots.where(
      (b) =>
          (slotTime.isAtSameMomentAs(b.startTime) ||
              slotTime.isAfter(b.startTime)) &&
          slotTime.isBefore(b.endTime),
    ).toList();

    if (blockedList.isEmpty) return;
    
    final blocked = blockedList.first;

    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Открыть время'),
            content: Text(
              'Открыть ${blocked.reasonLabel}?\n${DateFormat('HH:mm').format(blocked.startTime)} - ${DateFormat('HH:mm').format(blocked.endTime)}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Отмена'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                child: const Text(
                  'Открыть',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
    );

    if (confirmed == true) {
      try {
        final supabase = SupabaseService(Supabase.instance.client);
        await supabase.deleteBlockedTimeSlot(blocked.id);
        await _loadScheduleData();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Время открыто'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Ошибка: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  Future<void> _showAppointmentActionDialog(Appointment appointment) async {
    final action = await showDialog<String>(
      context: context,
      builder:
          (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Icon(Icons.schedule, color: Colors.indigo.shade700),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Действия с записью',
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Клиент: ${appointment.clientName ?? 'Неизвестный'}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  'Время: ${DateFormat('dd.MM.yyyy HH:mm').format(appointment.dateTime)}',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
                const SizedBox(height: 16),
                const Text('Выберите действие:'),
              ],
            ),
            actions: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context, 'cancel'),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.red.shade600,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.cancel, size: 18),
                          SizedBox(width: 6),
                          Text('Отменить'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, 'complete'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check, size: 18),
                          SizedBox(width: 6),
                          Text('Завершить'),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
    );

    if (action != null) {
      await _handleAppointmentAction(appointment, action);
    }
  }

  Future<void> _handleAppointmentAction(
    Appointment appointment,
    String action,
  ) async {
    try {
      final supabase = SupabaseService(Supabase.instance.client);

      if (action == 'complete') {
        await supabase.completeAppointment(appointment.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Запись завершена'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else if (action == 'cancel') {
        await supabase.updateAppointmentStatus(appointment.id, 'cancelled');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Запись отменена'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }

      // Перезагружаем данные для синхронизации
      await _loadScheduleData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }
}

class _TimeSlotItem {
  final DateTime time;
  final Appointment? appointment;
  final bool isBlocked;

  _TimeSlotItem({required this.time, this.appointment, this.isBlocked = false});
}
