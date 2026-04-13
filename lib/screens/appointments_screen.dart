import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/appointment.dart';
import '../providers/appointments_provider.dart';
import '../services/supabase_service.dart';

class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  final Map<String, String> _barberNamesById = {};
  final Set<String> _loadingBarberIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<AppointmentsProvider>(context, listen: false);
      if (provider.appointments.isEmpty && !provider.isLoading) {
        provider.loadAppointments();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Мои записи'),
          backgroundColor: Colors.indigo,
          foregroundColor: Colors.white,
          bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(icon: Icon(Icons.upcoming), text: 'Предстоящие'),
              Tab(icon: Icon(Icons.archive_outlined), text: 'Архивные'),
            ],
          ),
        ),
        body: Consumer<AppointmentsProvider>(
          builder: (context, provider, _) {
            if (provider.isLoading && provider.appointments.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }

          if (provider.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Ошибка: ${provider.error?.message ?? "Неизвестная ошибка"}',
                    style: const TextStyle(color: Colors.red),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      provider.clearError();
                      provider.refresh();
                    },
                    child: const Text('Повторить'),
                  ),
                ],
              ),
            );
          }

          _ensureBarberNamesLoaded(provider.appointments);

            final upcomingAppointments =
              provider.appointments
                  .where((appointment) => _isUpcoming(appointment, now))
                  .toList();
          final archivedAppointments =
              provider.appointments
                  .where((appointment) => _isArchived(appointment, now))
                  .toList();

            return TabBarView(
              children: [
                _buildAppointmentsList(
                  context: context,
                  appointments: upcomingAppointments,
                  provider: provider,
                  emptyText: 'Нет предстоящих записей',
                ),
                _buildAppointmentsList(
                  context: context,
                  appointments: archivedAppointments,
                  provider: provider,
                  emptyText: 'Архив пока пуст',
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildAppointmentsList({
    required BuildContext context,
    required List<Appointment> appointments,
    required AppointmentsProvider provider,
    required String emptyText,
  }) {
    if (appointments.isEmpty && !provider.hasMore) {
      return Center(child: Text(emptyText));
    }

    return RefreshIndicator(
      onRefresh: () => provider.refresh(),
      child: ListView.builder(
        itemCount: appointments.length + (provider.hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == appointments.length) {
            if (provider.isLoadingMore) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(16.0),
                  child: CircularProgressIndicator(),
                ),
              );
            }
            if (appointments.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: ElevatedButton(
                    onPressed: provider.loadMore,
                    child: const Text('Загрузить еще'),
                  ),
                ),
              );
            }
            provider.loadMore();
            return const SizedBox.shrink();
          }

          final appointment = appointments[index];
          return _buildAppointmentCard(context, appointment, provider);
        },
      ),
    );
  }

  bool _isUpcoming(Appointment appointment, DateTime now) {
    if (appointment.isCancelled || appointment.isCompleted || appointment.isNoShow) {
      return false;
    }
    return appointment.dateTime.isAfter(now);
  }

  bool _isArchived(Appointment appointment, DateTime now) {
    if (appointment.isCancelled || appointment.isCompleted || appointment.isNoShow) {
      return true;
    }
    return appointment.dateTime.isBefore(now);
  }

  Widget _buildAppointmentCard(
    BuildContext context,
    Appointment appointment,
    AppointmentsProvider provider,
  ) {
    final dateFormat = DateFormat('dd.MM.yyyy HH:mm', 'ru_RU');
    final dateTime = appointment.dateTime;

    Color statusColor;
    IconData statusIcon;
    String statusText;

    if (appointment.isCompleted) {
      statusColor = Colors.grey;
      statusIcon = Icons.check_circle;
      statusText = 'Завершено';
    } else if (appointment.isCancelled) {
      statusColor = Colors.red;
      statusIcon = Icons.cancel;
      statusText = 'Отменено';
    } else if (appointment.isNoShow) {
      statusColor = Colors.orange;
      statusIcon = Icons.person_off;
      statusText = 'Не пришел';
    } else {
      statusColor = Colors.green;
      statusIcon = Icons.schedule;
      statusText = 'Запланировано';
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Color.fromRGBO(
            (statusColor.r * 255.0).round() & 0xff,
            (statusColor.g * 255.0).round() & 0xff,
            (statusColor.b * 255.0).round() & 0xff,
            0.2,
          ),
          child: Icon(statusIcon, color: statusColor),
        ),
        title: Text(
          dateFormat.format(dateTime),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (appointment.service != null)
              Text('Услуга: ${appointment.service}'),
            Text(
              'Мастер: ${_barberNamesById[appointment.barberId] ?? 'Загрузка...'}',
            ),
            if (appointment.clientName != null)
              Text('Клиент: ${appointment.clientName}'),
            Text(statusText, style: TextStyle(color: statusColor)),
          ],
        ),
        trailing: !appointment.isCompleted && !appointment.isCancelled
            ? IconButton(
                icon: const Icon(Icons.cancel, color: Colors.red),
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Отменить запись?'),
                      content: const Text(
                        'Вы уверены, что хотите отменить эту запись?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Нет'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Да'),
                        ),
                      ],
                    ),
                  );

                  if (confirmed == true && context.mounted) {
                    await provider.cancelAppointment(appointment.id);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Запись отменена')),
                      );
                    }
                  }
                },
              )
            : null,
      ),
    );
  }

  void _ensureBarberNamesLoaded(List<Appointment> appointments) {
    final missingIds =
        appointments
            .map((appointment) => appointment.barberId)
            .where(
              (barberId) =>
                  barberId.isNotEmpty &&
                  !_barberNamesById.containsKey(barberId) &&
                  !_loadingBarberIds.contains(barberId),
            )
            .toSet()
            .toList();

    if (missingIds.isEmpty) return;

    _loadingBarberIds.addAll(missingIds);
    unawaited(_loadBarberNames(missingIds));
  }

  Future<void> _loadBarberNames(List<String> barberIds) async {
    final supabase = SupabaseService(Supabase.instance.client);
    final loaded = <String, String>{};

    for (final barberId in barberIds) {
      try {
        final profile = await supabase.getBarberProfile(barberId);
        final name = (profile?['name'] as String?)?.trim();
        loaded[barberId] = (name != null && name.isNotEmpty) ? name : 'Неизвестный мастер';
      } catch (_) {
        loaded[barberId] = 'Неизвестный мастер';
      }
    }

    if (!mounted) return;
    setState(() {
      _barberNamesById.addAll(loaded);
      _loadingBarberIds.removeAll(barberIds);
    });
  }
}
