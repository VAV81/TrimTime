import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/barber.dart';
import '../models/appointment.dart';
import '../models/dependent_client.dart';
import '../models/blocked_time_slot.dart';
import '../services/supabase_service.dart';
import '../providers/auth_provider.dart';
import 'appointments_screen.dart';

class AppointmentScreen extends StatefulWidget {
  final Barber barber;
  const AppointmentScreen({super.key, required this.barber});

  @override
  State<AppointmentScreen> createState() => _AppointmentScreenState();
}

class _AppointmentScreenState extends State<AppointmentScreen> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _confirmSectionKey = GlobalKey();
  DateTime? _selectedDate;
  DateTime? _selectedDateTime;
  List<Appointment> _existingAppointments = [];
  List<BlockedTimeSlot> _blockedSlots = [];
  /// Кэш слотов: пересчёт не в build (раньше десятки print на каждый кадр давали jank).
  List<DateTime> _availableSlots = [];
  List<DependentClient> _dependentClients = [];
  DependentClient? _selectedDependent;
  bool _isLoading = false;
  bool _isLoadingSlots = false;
  /// Индикатор фонового обновления без полного setState всего экрана.
  final ValueNotifier<bool> _refreshingNotifier = ValueNotifier(false);
  String? _error;
  Timer? _refreshTimer;
  Map<String, dynamic>? _clientProfile;
  List<Map<String, dynamic>> _barberServices = [];
  String? _selectedServiceId;
  bool _isLoadingServices = false;
  int _dateRequestVersion = 0;
  final Map<String, _DaySlotsCacheEntry> _daySlotsCache = {};
  static const int _maxCachedDays = 14;

  // Статический callback для уведомления о новых записях
  static void Function(String barberId)? _onAppointmentCreated;

  static void setAppointmentCreatedCallback(
    void Function(String barberId) callback,
  ) {
    _onAppointmentCreated = callback;
  }

  static void clearAppointmentCreatedCallback() {
    _onAppointmentCreated = null;
  }

  // Рабочие часы мастера
  static const int workStartHour = 9;
  static const int workEndHour = 19;

  @override
  void initState() {
    super.initState();
    // Откладываем загрузку до готовности контекста
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadDependentClients();
        _loadClientProfile();
        _loadBarberServices();
      }
    });

    // Устанавливаем callback для уведомлений о новых записях
    _AppointmentScreenState.setAppointmentCreatedCallback((barberId) {
      if (barberId == widget.barber.id && mounted) {
        if (kDebugMode) {
          debugPrint(
            'DEBUG [CLIENT]: Received appointment notification for barber $barberId',
          );
        }
        _refreshSlots();
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _scrollController.dispose();
    _AppointmentScreenState.clearAppointmentCreatedCallback();
    _refreshingNotifier.dispose();
    super.dispose();
  }

  void _startAutoRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 15), (timer) {
      if (_selectedDate != null && mounted) {
        _refreshSlots();
      }
    });
  }

  void _stopAutoRefresh() {
    _refreshTimer?.cancel();
  }

  String _dayKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  void _putDayCache(
    DateTime date,
    List<Appointment> appointments,
    List<BlockedTimeSlot> blockedSlots,
  ) {
    final key = _dayKey(date);
    _daySlotsCache[key] = _DaySlotsCacheEntry(
      appointments: List<Appointment>.from(appointments),
      blockedSlots: List<BlockedTimeSlot>.from(blockedSlots),
    );
    if (_daySlotsCache.length > _maxCachedDays) {
      _daySlotsCache.remove(_daySlotsCache.keys.first);
    }
  }

  Future<void> _refreshSlots() async {
    if (_selectedDate == null || _isLoadingSlots || _refreshingNotifier.value) {
      return;
    }
    final requestVersion = _dateRequestVersion;
    final date = _selectedDate!;

    _refreshingNotifier.value = true;

    try {
      final supabase = SupabaseService(Supabase.instance.client);
      final startOfDay = DateTime(
        date.year,
        date.month,
        date.day,
        0,
        0,
      );
      final endOfDay = DateTime(
        date.year,
        date.month,
        date.day,
        23,
        59,
      );

      final result = await Future.wait([
        supabase.getAllAppointmentsForBarberOnDate(
          widget.barber.id,
          startOfDay,
          endOfDay,
        ),
        supabase.getBlockedTimeSlots(
          widget.barber.id,
          startOfDay,
          endOfDay,
        ),
      ]);
      if (mounted &&
          requestVersion == _dateRequestVersion &&
          _selectedDate != null &&
          _sameCalendarDay(_selectedDate!, date)) {
        final newAppointments = result[0] as List<Appointment>;
        final blockedSlots = result[1] as List<BlockedTimeSlot>;
        _putDayCache(date, newAppointments, blockedSlots);
        // Проверяем, изменились ли данные
        if (_appointmentsChanged(newAppointments) ||
            _blockedSlotsChanged(blockedSlots)) {
          setState(() {
            _existingAppointments = newAppointments;
            _blockedSlots = blockedSlots;
            _recomputeAvailableSlots();
          });
          if (kDebugMode) {
            debugPrint(
              'DEBUG [CLIENT]: Slots refreshed - appointments: ${_existingAppointments.length}, blocked: ${_blockedSlots.length}',
            );
          }
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('DEBUG [CLIENT]: Error refreshing slots: $e');
      }
    } finally {
      if (!mounted) return;
      _refreshingNotifier.value = false;
      // «Сегодня»: убрать прошедшие слоты без полного setState, только если список изменился.
      final d = _selectedDate;
      if (d != null && _sameCalendarDay(d, DateTime.now())) {
        final before = List<DateTime>.from(_availableSlots);
        _recomputeAvailableSlots();
        if (!_dateTimeListsEqual(before, _availableSlots)) {
          setState(() {});
        }
      }
    }
  }

  static bool _sameCalendarDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static bool _dateTimeListsEqual(List<DateTime> a, List<DateTime> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  bool _appointmentsChanged(List<Appointment> newAppointments) {
    if (_existingAppointments.length != newAppointments.length) return true;

    for (int i = 0; i < _existingAppointments.length; i++) {
      if (_existingAppointments[i].id != newAppointments[i].id ||
          _existingAppointments[i].status != newAppointments[i].status) {
        return true;
      }
    }
    return false;
  }

  bool _blockedSlotsChanged(List<BlockedTimeSlot> newBlocked) {
    if (_blockedSlots.length != newBlocked.length) return true;

    for (int i = 0; i < _blockedSlots.length; i++) {
      if (_blockedSlots[i].id != newBlocked[i].id) {
        return true;
      }
    }
    return false;
  }

  Future<void> _loadDependentClients() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final clientId = authProvider.user?.id;
    if (clientId != null) {
      final supabase = SupabaseService(Supabase.instance.client);
      final dependents = await supabase.getDependentClients(clientId);
      if (!mounted) return;
      setState(() {
        _dependentClients = dependents;
      });
    }
  }

  Future<void> _loadClientProfile() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final clientId = authProvider.user?.id;
    if (clientId != null) {
      try {
        final supabase = SupabaseService(Supabase.instance.client);
        final profile = await supabase.getClientProfile(clientId);
        if (mounted) {
          setState(() {
            _clientProfile = profile;
          });
        }
      } catch (e) {
        print('DEBUG: Error loading client profile: $e');
      }
    }
  }

  Future<void> _loadBarberServices() async {
    setState(() => _isLoadingServices = true);
    try {
      final supabase = SupabaseService(Supabase.instance.client);
      final services = await supabase.getBarberServices(widget.barber.id);
      if (!mounted) return;
      setState(() {
        _barberServices = services;
        if (_selectedServiceId != null &&
            !_barberServices.any((s) => s['id'].toString() == _selectedServiceId)) {
          _selectedServiceId = null;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _barberServices = [];
        _selectedServiceId = null;
      });
    } finally {
      if (mounted) {
        setState(() => _isLoadingServices = false);
      }
    }
  }

  Map<String, dynamic>? get _selectedService {
    if (_selectedServiceId == null) return null;
    for (final service in _barberServices) {
      if (service['id'].toString() == _selectedServiceId) {
        return service;
      }
    }
    return null;
  }

  String _servicePriceLabel(Map<String, dynamic> service) {
    final price = service['price'];
    return price == null ? '' : '$price ₽';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Запись к ${widget.barber.name}'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        controller: _scrollController,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // Информация о мастере в стиле карточки
              Card(
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 30,
                        backgroundColor: Colors.indigo.shade100,
                        child: widget.barber.avatarUrl != null &&
                                widget.barber.avatarUrl!.isNotEmpty
                            ? ClipOval(
                                child: Image.network(
                                  widget.barber.avatarUrl!,
                                  width: 60,
                                  height: 60,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Icon(
                                      Icons.content_cut,
                                      color: Colors.indigo.shade700,
                                      size: 30,
                                    );
                                  },
                                  loadingBuilder: (context, child, loadingProgress) {
                                    if (loadingProgress == null) return child;
                                    return const SizedBox(
                                      width: 30,
                                      height: 30,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    );
                                  },
                                ),
                              )
                            : Icon(
                                Icons.content_cut,
                                color: Colors.indigo.shade700,
                                size: 30,
                              ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.barber.name,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (widget.barber.specialization != null)
                              Row(
                                children: [
                                  Icon(
                                    Icons.star,
                                    size: 16,
                                    color: Colors.amber.shade700,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      widget.barber.specialization!,
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            if (widget.barber.phone != null &&
                                widget.barber.phone!.isNotEmpty)
                              Row(
                                children: [
                                  Icon(
                                    Icons.phone,
                                    size: 16,
                                    color: Colors.grey.shade600,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    widget.barber.phone!,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Выбор услуги мастера
              Card(
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Выберите услугу',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_isLoadingServices)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: CircularProgressIndicator(),
                          ),
                        )
                      else if (_barberServices.isEmpty)
                        const Text(
                          'У мастера пока нет добавленных услуг',
                          style: TextStyle(color: Colors.grey),
                        )
                      else
                        DropdownButtonFormField<String>(
                          initialValue: _selectedServiceId,
                          isExpanded: true,
                          decoration: InputDecoration(
                            hintText: 'Выберите услугу',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          items:
                              _barberServices.map((service) {
                                final serviceId = service['id'].toString();
                                final serviceName =
                                    (service['name'] as String?)?.trim().isNotEmpty == true
                                        ? service['name'] as String
                                        : 'Без названия';
                                final priceLabel = _servicePriceLabel(service);
                                return DropdownMenuItem<String>(
                                  value: serviceId,
                                  child: Text(
                                    priceLabel.isEmpty
                                        ? serviceName
                                        : '$serviceName • $priceLabel',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedServiceId = value;
                            });
                          },
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Выбор для кого запись
              Card(
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Для кого запись?',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildClientSelector(),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Выбор даты
              Card(
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Выберите дату',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(height: 80, child: _buildDateSelector()),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Доступные временные слоты
              if (_selectedDate != null) ...[
                Card(
                  elevation: 4,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'Выберите время',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            ValueListenableBuilder<bool>(
                              valueListenable: _refreshingNotifier,
                              builder: (context, refreshing, _) {
                                if (!refreshing) {
                                  return const SizedBox.shrink();
                                }
                                return Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const SizedBox(width: 8),
                                    const SizedBox(
                                      width: 12,
                                      height: 12,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'обновление...',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade600,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 400,
                          child:
                              _isLoadingSlots
                                  ? const Center(
                                    child: CircularProgressIndicator(),
                                  )
                                  : _buildTimeSlots(),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else
                Card(
                  elevation: 4,
                  child: SizedBox(
                    height: 400, // Фиксированная высота для сообщения
                    child: const Center(
                      child: Text(
                        'Выберите дату для просмотра доступного времени',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  ),
                ),
              // Кнопка подтверждения
              if (_selectedDateTime != null) ...[
                const SizedBox(height: 16),
                Card(
                  key: _confirmSectionKey,
                  elevation: 4,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              _error!,
                              style: const TextStyle(color: Colors.red),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        SizedBox(
                          height: 52,
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _book,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.indigo,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child:
                                _isLoading
                                    ? const CircularProgressIndicator(
                                      color: Colors.white,
                                    )
                                    : const Text(
                                      'Подтвердить запись',
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: Colors.white,
                                      ),
                                    ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClientSelector() {
    // Получаем данные клиента из профиля
    final clientName = _clientProfile?['name'] ?? 'Клиент';
    final clientPhone = _clientProfile?['phone'] ?? '';

    return Column(
      children: [
        // Карточка "Себя"
        _buildClientCard(
          name: clientName,
          subtitle: clientPhone.isNotEmpty ? clientPhone : null,
          icon: Icons.person,
          iconColor: Colors.indigo,
          isSelected: _selectedDependent == null,
          onTap: () {
            setState(() {
              _selectedDependent = null;
            });
          },
          canDelete: false,
        ),
        const SizedBox(height: 8),
        // Зависимые клиенты
        ..._dependentClients.map((dependent) {
          final isSelected = _selectedDependent?.id == dependent.id;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _buildClientCard(
              name: dependent.name,
              subtitle: dependent.relationshipLabel,
              icon: dependent.relationshipIcon,
              iconColor: Colors.blue,
              isSelected: isSelected,
              onTap: () {
                setState(() {
                  _selectedDependent = dependent;
                });
              },
              canDelete: true,
              onDelete: () => _showDeleteDependentDialog(dependent),
            ),
          );
        }),
        // Кнопка добавления
        InkWell(
          onTap: _showAddDependentDialog,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade300, width: 1),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add, size: 20, color: Colors.indigo.shade700),
                const SizedBox(width: 8),
                Text(
                  'Добавить нового клиента',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Colors.indigo.shade700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildClientCard({
    required String name,
    String? subtitle,
    required IconData icon,
    required Color iconColor,
    required bool isSelected,
    required VoidCallback onTap,
    required bool canDelete,
    VoidCallback? onDelete,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? Colors.indigo.shade50 : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? Colors.indigo : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            // Иконка
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color:
                    isSelected
                        ? Colors.indigo
                        : iconColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(
                icon,
                size: 24,
                color: isSelected ? Colors.white : iconColor,
              ),
            ),
            const SizedBox(width: 12),
            // Информация
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w500,
                      color: isSelected ? Colors.indigo.shade900 : Colors.black,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                ],
              ),
            ),
            // Индикатор выбора или кнопка удаления
            if (isSelected)
              Icon(Icons.check_circle, color: Colors.indigo, size: 24)
            else if (canDelete && onDelete != null)
              IconButton(
                icon: Icon(Icons.delete, color: Colors.red.shade400, size: 20),
                onPressed: onDelete,
                tooltip: 'Удалить',
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showDeleteDependentDialog(DependentClient dependent) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Удалить клиента?'),
            content: Text(
              'Вы уверены, что хотите удалить "${dependent.name}" из списка?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Отмена'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text(
                  'Удалить',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
    );

    if (confirmed == true) {
      try {
        final supabase = SupabaseService(Supabase.instance.client);
        await supabase.deleteDependentClient(dependent.id);

        // Если был выбран удаляемый клиент, сбрасываем выбор
        if (_selectedDependent?.id == dependent.id) {
          setState(() {
            _selectedDependent = null;
          });
        }

        await _loadDependentClients();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${dependent.name} удален(а) из списка'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Ошибка удаления: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _showAddDependentDialog() async {
    final nameController = TextEditingController();
    String selectedType = 'adult'; // 'adult' или 'child'

    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, setState) => AlertDialog(
                  title: const Text('Записать'),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          controller: nameController,
                          decoration: const InputDecoration(
                            labelText: 'Имя',
                            hintText: 'Введите имя',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.person),
                          ),
                          textCapitalization: TextCapitalization.words,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Возраст',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap:
                                    () =>
                                        setState(() => selectedType = 'adult'),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color:
                                        selectedType == 'adult'
                                            ? Colors.indigo
                                            : Colors.grey.shade200,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color:
                                          selectedType == 'adult'
                                              ? Colors.indigo
                                              : Colors.grey.shade400,
                                      width: 2,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Icon(
                                        Icons.person,
                                        size: 32,
                                        color:
                                            selectedType == 'adult'
                                                ? Colors.white
                                                : Colors.grey.shade700,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Взрослый',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color:
                                              selectedType == 'adult'
                                                  ? Colors.white
                                                  : Colors.black,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: InkWell(
                                onTap:
                                    () =>
                                        setState(() => selectedType = 'child'),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color:
                                        selectedType == 'child'
                                            ? Colors.indigo
                                            : Colors.grey.shade200,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color:
                                          selectedType == 'child'
                                              ? Colors.indigo
                                              : Colors.grey.shade400,
                                      width: 2,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Icon(
                                        Icons.child_care,
                                        size: 32,
                                        color:
                                            selectedType == 'child'
                                                ? Colors.white
                                                : Colors.grey.shade700,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Ребенок',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color:
                                              selectedType == 'child'
                                                  ? Colors.white
                                                  : Colors.black,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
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
                        'Добавить',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
          ),
    );

    if (confirmed == true && nameController.text.isNotEmpty) {
      try {
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        final clientId = authProvider.user?.id;
        if (clientId != null) {
          final supabase = SupabaseService(Supabase.instance.client);
          await supabase.createDependentClient(
            parentClientId: clientId,
            name: nameController.text,
            relationship: selectedType, // 'adult' или 'child'
          );
          await _loadDependentClients();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '${nameController.text} добавлен${selectedType == 'child' ? '(а)' : ''}',
                ),
                backgroundColor: Colors.green,
              ),
            );
          }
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

  Widget _buildDateSelector() {
    final today = DateTime.now();
    return ListView.builder(
      scrollDirection: Axis.horizontal,
      itemCount: 14, // 2 недели вперед
      itemBuilder: (context, index) {
        final date = today.add(Duration(days: index));
        final isSelected =
            _selectedDate != null &&
            date.year == _selectedDate!.year &&
            date.month == _selectedDate!.month &&
            date.day == _selectedDate!.day;

        return GestureDetector(
          onTap: () => _selectDate(date),
          child: Container(
            width: 70,
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: isSelected ? Colors.indigo : Colors.grey.shade200,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _getWeekday(date.weekday),
                  style: TextStyle(
                    fontSize: 11,
                    color: isSelected ? Colors.white : Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${date.day}',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: isSelected ? Colors.white : Colors.black,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _getMonth(date.month),
                  style: TextStyle(
                    fontSize: 11,
                    color: isSelected ? Colors.white : Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTimeSlots() {
    if (_availableSlots.isEmpty) {
      return const Center(
        child: Text(
          'На эту дату нет доступных слотов',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    return GridView.builder(
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        childAspectRatio: 2,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: _availableSlots.length,
      itemBuilder: (context, index) {
        final slot = _availableSlots[index];
        final isSelected =
            _selectedDateTime != null &&
            slot.hour == _selectedDateTime!.hour &&
            slot.minute == _selectedDateTime!.minute &&
            slot.day == _selectedDateTime!.day;

        return InkWell(
          onTap: () {
            setState(() {
              _selectedDateTime = slot;
            });
            _scrollToConfirmSection();
          },
          child: Container(
            decoration: BoxDecoration(
              color: isSelected ? Colors.indigo : Colors.white,
              border: Border.all(
                color: isSelected ? Colors.indigo : Colors.grey.shade300,
                width: 2,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Text(
                '${slot.hour}:${slot.minute.toString().padLeft(2, '0')}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? Colors.white : Colors.black,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _selectDate(DateTime date) async {
    if (!mounted) return;
    final requestVersion = ++_dateRequestVersion;
    final cached = _daySlotsCache[_dayKey(date)];
    if (cached != null) {
      setState(() {
        _selectedDate = date;
        _selectedDateTime = null;
        _isLoadingSlots = false;
        _error = null;
        _existingAppointments = List<Appointment>.from(cached.appointments);
        _blockedSlots = List<BlockedTimeSlot>.from(cached.blockedSlots);
        _recomputeAvailableSlots();
      });
      _startAutoRefresh();
      unawaited(_refreshSlots());
      return;
    }
    setState(() {
      _selectedDate = date;
      _selectedDateTime = null;
      _isLoadingSlots = true;
      _error = null;
      _availableSlots = [];
    });

    // Загружаем существующие записи для этого мастера на выбранную дату
    try {
      final supabase = SupabaseService(Supabase.instance.client);
      final startOfDay = DateTime(date.year, date.month, date.day, 0, 0);
      final endOfDay = DateTime(date.year, date.month, date.day, 23, 59);

      final result = await Future.wait([
        supabase.getAllAppointmentsForBarberOnDate(
          widget.barber.id,
          startOfDay,
          endOfDay,
        ),
        supabase.getBlockedTimeSlots(
          widget.barber.id,
          startOfDay,
          endOfDay,
        ),
      ]);
      if (!mounted || requestVersion != _dateRequestVersion) return;
      final appointments = result[0] as List<Appointment>;
      final blockedSlots = result[1] as List<BlockedTimeSlot>;
      _putDayCache(date, appointments, blockedSlots);

      setState(() {
        _existingAppointments = appointments;
        _blockedSlots = blockedSlots;
        _isLoadingSlots = false;
        _recomputeAvailableSlots();
      });

      // Запускаем автообновление для выбранной даты
      _startAutoRefresh();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingSlots = false;
        _error = 'Ошибка загрузки слотов: $e';
      });
    }
  }

  void _recomputeAvailableSlots() {
    _availableSlots = _computeAvailableTimeSlots();
  }

  List<DateTime> _computeAvailableTimeSlots() {
    if (_selectedDate == null) return [];

    final slots = <DateTime>[];
    final now = DateTime.now();

    final bookedSlots = <int>{};
    for (final apt in _existingAppointments) {
      if (apt.isScheduled || apt.isCompleted) {
        bookedSlots.add(apt.dateTime.hour * 60 + apt.dateTime.minute);
      }
    }

    for (int hour = workStartHour; hour < workEndHour; hour++) {
      for (int minute = 0; minute < 60; minute += 15) {
        final slotTime = DateTime(
          _selectedDate!.year,
          _selectedDate!.month,
          _selectedDate!.day,
          hour,
          minute,
        );

        if (slotTime.isBefore(now)) continue;

        final isBooked = bookedSlots.contains(hour * 60 + minute);

        final isBlocked = _blockedSlots.any((blocked) {
          final slotStart = slotTime;
          final slotEnd = slotTime.add(const Duration(minutes: 15));
          final hasOverlap =
              slotStart.isBefore(blocked.endTime) &&
              slotEnd.isAfter(blocked.startTime);

          return hasOverlap;
        });

        if (!isBooked && !isBlocked) {
          slots.add(slotTime);
        }
      }
    }
    return slots;
  }

  String _getWeekday(int weekday) {
    const days = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
    return days[weekday - 1];
  }

  String _getMonth(int month) {
    const months = [
      'янв',
      'фев',
      'мар',
      'апр',
      'май',
      'июн',
      'июл',
      'авг',
      'сен',
      'окт',
      'ноя',
      'дек',
    ];
    return months[month - 1];
  }

  Future<void> _book() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final supabase = SupabaseService(Supabase.instance.client);
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final clientId = authProvider.user?.id;
      if (clientId == null) {
        if (!mounted) return;
        setState(() => _error = 'Ошибка: не найден пользователь');
        return;
      }

      if (_barberServices.isNotEmpty && _selectedServiceId == null) {
        if (!mounted) return;
        setState(() => _error = 'Пожалуйста, выберите услугу');
        return;
      }

      // Определяем имя клиента для записи
      String clientName;
      if (_selectedDependent != null) {
        clientName = _selectedDependent!.name;
      } else {
        // Берем имя из уже загруженного профиля клиента
        clientName = _clientProfile?['name'] ?? 'Клиент';
      }
      final selectedServiceName = _selectedService?['name']?.toString();

      await supabase.createAppointment(
        clientId,
        widget.barber.id,
        _selectedDateTime!,
        service: selectedServiceName,
        dependentClientId: _selectedDependent?.id,
        clientName: clientName,
      );

      // Немедленно обновляем слоты после успешной записи
      if (kDebugMode) {
        debugPrint(
          'DEBUG [CLIENT]: Appointment created, triggering immediate refresh',
        );
      }
      await _refreshSlots();

      // Уведомляем другие экраны о новой записи
      _AppointmentScreenState._onAppointmentCreated?.call(widget.barber.id);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Запись для ${_selectedDependent?.name ?? 'вас'} успешно создана!',
            ),
            backgroundColor: Colors.green,
          ),
        );
        _stopAutoRefresh();

        // Перенаправляем на экран "Мои записи"
        // Закрываем все предыдущие экраны до HomeScreen
        Navigator.of(context).popUntil((route) => route.isFirst);

        // Открываем экран "Мои записи"
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const AppointmentsScreen()),
        );
      }
    } catch (e) {
      String errorMessage;
      if (e.toString().contains('уже занято другим клиентом')) {
        errorMessage =
            'Это время уже занято другим клиентом. Пожалуйста, выберите другое время.';
        // Обновляем список доступных слотов
        final selectedDate = _selectedDate;
        if (selectedDate != null) {
          unawaited(_selectDate(selectedDate));
        }
      } else {
        errorMessage = 'Ошибка записи: $e';
      }

      if (!mounted) return;
      setState(() => _error = errorMessage);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  void _scrollToConfirmSection() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final targetContext = _confirmSectionKey.currentContext;
      if (targetContext == null) return;
      Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        alignment: 0.15,
      );
    });
  }
}

final class _DaySlotsCacheEntry {
  const _DaySlotsCacheEntry({
    required this.appointments,
    required this.blockedSlots,
  });

  final List<Appointment> appointments;
  final List<BlockedTimeSlot> blockedSlots;
}
