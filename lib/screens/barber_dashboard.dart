import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/supabase_service.dart';
import '../models/client.dart';
import '../models/appointment.dart';
import '../providers/auth_provider.dart';
import 'barber_schedule_screen.dart';
import 'profile_screen.dart';
import 'auth/auth_wrapper.dart';

class BarberDashboard extends StatefulWidget {
  const BarberDashboard({super.key});

  @override
  State<BarberDashboard> createState() => _BarberDashboardState();
}

class _BarberDashboardState extends State<BarberDashboard> {
  List<Client> _clients = [];
  List<Appointment> _appointments = [];
  Map<String, Client> _clientsById = {};
  Map<String, int> _appointmentsCountByClientId = {};
  List<Appointment> _todayAppointments = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final supabaseService = SupabaseService(Supabase.instance.client);
      final results = await Future.wait([
        supabaseService.getClientsForBarber(),
        supabaseService.getAppointmentsForBarber(),
      ]);
      if (!mounted) return;
      final clients = results[0] as List<Client>;
      final appointments = results[1] as List<Appointment>;
      final clientsById = <String, Client>{
        for (final c in clients) c.id: c,
      };
      final appointmentsCountByClientId = <String, int>{};
      for (final apt in appointments) {
        appointmentsCountByClientId.update(
          apt.clientId,
          (v) => v + 1,
          ifAbsent: () => 1,
        );
      }
      final today = DateTime.now();
      final todayAppointments = appointments.where((apt) {
        if (apt.isCancelled) return false;
        final d = apt.dateTime;
        return d.year == today.year && d.month == today.month && d.day == today.day;
      }).toList();

      setState(() {
        _clients = clients;
        _appointments = appointments;
        _clientsById = clientsById;
        _appointmentsCountByClientId = appointmentsCountByClientId;
        _todayAppointments = todayAppointments;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Ошибка загрузки данных: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Панель мастера'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BarberScheduleScreen()),
              );
              // Обновляем данные при возврате с экрана расписания
              _loadData();
            },
            tooltip: 'Мое расписание',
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
              : DefaultTabController(
                length: 2,
                child: Column(
                  children: [
                    const TabBar(
                      tabs: [
                        Tab(text: 'Мои записи', icon: Icon(Icons.schedule)),
                        Tab(text: 'Мои клиенты', icon: Icon(Icons.people)),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [_buildAppointmentsTab(), _buildClientsTab()],
                      ),
                    ),
                  ],
                ),
              ),
    );
  }

  Widget _buildAppointmentsTab() {
    if (_todayAppointments.isEmpty) {
      return const Center(
        child: Text(
          'У вас нет записей на сегодня',
          style: TextStyle(fontSize: 16, color: Colors.grey),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Сегодня',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ..._todayAppointments.map(
          (appointment) => _buildAppointmentCard(appointment),
        ),
      ],
    );
  }

  Widget _buildAppointmentCard(Appointment appointment) {
    final dateTime = appointment.dateTime;
    final client =
        _clientsById[appointment.clientId] ??
        Client(id: '', name: 'Неизвестный клиент', phone: '');

    // Цветовая индикация
    Color cardColor;
    Color iconColor;
    IconData statusIcon;

    if (appointment.isCompleted) {
      cardColor = Colors.grey.shade300;
      iconColor = Colors.grey.shade700;
      statusIcon = Icons.check_circle;
    } else if (appointment.isCancelled) {
      cardColor = Colors.red.shade100;
      iconColor = Colors.red.shade700;
      statusIcon = Icons.cancel;
    } else {
      // Предстоящая запись
      cardColor = Colors.green.shade100;
      iconColor = Colors.green.shade700;
      statusIcon = Icons.schedule;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: cardColor,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: Stack(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor:
                  client.avatarUrl != null && client.avatarUrl!.isNotEmpty
                      ? Colors.transparent
                      : iconColor,
              child:
                  client.avatarUrl != null && client.avatarUrl!.isNotEmpty
                      ? ClipOval(
                        child: Image.network(
                          client.avatarUrl!,
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Icon(
                              statusIcon,
                              color: Colors.white,
                              size: 20,
                            );
                          },
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            );
                          },
                        ),
                      )
                      : Icon(statusIcon, color: Colors.white, size: 20),
            ),
            // Индикатор статуса в углу аватара
            if (client.avatarUrl != null && client.avatarUrl!.isNotEmpty)
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: iconColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Icon(statusIcon, size: 10, color: Colors.white),
                ),
              ),
          ],
        ),
        title: Row(
          children: [
            Expanded(child: Text(client.name)),
            if (appointment.clientName != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.indigo.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  appointment.clientName!,
                  style: TextStyle(fontSize: 11, color: Colors.indigo.shade700),
                ),
              ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.phone, size: 14, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Text(client.phone),
              ],
            ),
            if (appointment.service != null &&
                appointment.service!.trim().isNotEmpty) ...[
              const SizedBox(height: 2),
              Row(
                children: [
                  Icon(Icons.work_outline, size: 14, color: Colors.grey.shade600),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      appointment.service!,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 2),
            Row(
              children: [
                Icon(Icons.access_time, size: 14, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Text(
                  '${dateTime.day}.${dateTime.month}.${dateTime.year} в ${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}',
                ),
              ],
            ),
          ],
        ),
        trailing:
            appointment.isCompleted || appointment.isCancelled
                ? null
                : PopupMenuButton(
                  itemBuilder:
                      (context) => [
                        const PopupMenuItem(
                          value: 'complete',
                          child: Row(
                            children: [
                              Icon(Icons.check, color: Colors.green),
                              SizedBox(width: 8),
                              Text('Завершить'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'cancel',
                          child: Row(
                            children: [
                              Icon(Icons.cancel, color: Colors.red),
                              SizedBox(width: 8),
                              Text('Отменить'),
                            ],
                          ),
                        ),
                      ],
                  onSelected:
                      (value) => _handleAppointmentAction(appointment, value),
                ),
      ),
    );
  }

  Widget _buildClientsTab() {
    if (_clients.isEmpty) {
      return const Center(
        child: Text(
          'У вас пока нет клиентов',
          style: TextStyle(fontSize: 16, color: Colors.grey),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _clients.length,
      itemBuilder: (context, index) {
        final client = _clients[index];
        final clientAppointments = _appointmentsCountByClientId[client.id] ?? 0;

        return Card(
          child: ListTile(
            leading: CircleAvatar(
              radius: 28,
              backgroundColor: Colors.indigo.shade100,
              child:
                  client.avatarUrl != null && client.avatarUrl!.isNotEmpty
                      ? ClipOval(
                        child: Image.network(
                          client.avatarUrl!,
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Text(
                              client.name.isNotEmpty
                                  ? client.name[0].toUpperCase()
                                  : '?',
                              style: TextStyle(
                                color: Colors.indigo.shade700,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            );
                          },
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return const SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            );
                          },
                        ),
                      )
                      : Text(
                        client.name.isNotEmpty
                            ? client.name[0].toUpperCase()
                            : '?',
                        style: TextStyle(
                          color: Colors.indigo.shade700,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
            ),
            title: Text(client.name),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Тел: ${client.phone}',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                Text('Записей: $clientAppointments'),
              ],
            ),
            onTap: () => _showClientDetails(client),
          ),
        );
      },
    );
  }

  void _handleAppointmentAction(Appointment appointment, String action) async {
    try {
      final supabaseService = SupabaseService(Supabase.instance.client);

      if (action == 'complete') {
        await supabaseService.completeAppointment(appointment.id);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Запись завершена'),
            backgroundColor: Colors.green,
          ),
        );
        _loadData(); // Перезагружаем данные
      } else if (action == 'cancel') {
        await supabaseService.updateAppointmentStatus(
          appointment.id,
          'cancelled',
        );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Запись отменена'),
            backgroundColor: Colors.orange,
          ),
        );
        _loadData(); // Перезагружаем данные
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _showClientDetails(Client client) {
    final clientAppointments =
        _appointments.where((apt) => apt.clientId == client.id).toList();

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(client.name),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Телефон: ${client.phone}'),
                const SizedBox(height: 16),
                Text('История записей (${clientAppointments.length}):'),
                const SizedBox(height: 8),
                ...clientAppointments.take(5).map((apt) {
                  final dateTime = apt.dateTime;
                  return Text(
                    '• ${dateTime.day}.${dateTime.month}.${dateTime.year} в ${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}',
                  );
                }),
                if (clientAppointments.length > 5)
                  Text('... и еще ${clientAppointments.length - 5}'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Закрыть'),
              ),
            ],
          ),
    );
  }
}
