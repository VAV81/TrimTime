import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/child.dart';
import '../services/database_service.dart';
import '../models/schedule.dart';

class AppStrings {
  static const scheduleTitle = 'Расписание занятий';
  static const availableTime = 'Доступное время:';
  static const selectDay = 'Выберите день';
  static const errorLoading = 'Ошибка загрузки:';
  static const errorLoadingChildren = 'Ошибка загрузки детей:';
  static const addChildFirst = 'Сначала добавьте ребенка';
  static const booked = 'Записан:';
  static const free = 'Свободно';
  static const book = 'Записать';
  static const error = 'Ошибка:';
}

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  CalendarFormat _calendarFormat = CalendarFormat.week;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;

  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final db = Provider.of<DatabaseService>(context);
    final scheduleStream = db.schedules;
    final childrenStream = db.children;

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.scheduleTitle)),
      body: Column(
        children: [
          TableCalendar(
            locale: 'ru_RU',
            firstDay: DateTime(2023),
            lastDay: DateTime.now().add(const Duration(days: 365)),
            focusedDay: _focusedDay,
            calendarFormat: _calendarFormat,
            selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
            onDaySelected: (selectedDay, focusedDay) {
              setState(() {
                _selectedDay = selectedDay;
                _focusedDay = focusedDay;
              });
            },
            onFormatChanged: (format) {
              setState(() => _calendarFormat = format);
            },
            onPageChanged: (focusedDay) => _focusedDay = focusedDay,
            startingDayOfWeek: StartingDayOfWeek.monday,
            headerStyle: HeaderStyle(
              titleCentered: true,
              formatButtonVisible: false,
              titleTextFormatter:
                  (date, _) => '${_monthName(date.month)} ${date.year}',
            ),
            daysOfWeekHeight: 36,
            daysOfWeekStyle: const DaysOfWeekStyle(
              weekendStyle: TextStyle(color: Colors.red, fontSize: 18),
              weekdayStyle: TextStyle(fontSize: 18),
            ),
            calendarBuilders: CalendarBuilders(
              dowBuilder: (context, day) {
                final text = _dayOfWeekName(day.weekday);
                return Center(
                  child: Text(
                    text,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 20),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0),
            child: Text(
              AppStrings.availableTime,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: StreamBuilder<List<Schedule>>(
              stream: scheduleStream,
              builder: (context, scheduleSnapshot) {
                if (scheduleSnapshot.hasError) {
                  return Center(
                    child: Text(
                      '${AppStrings.errorLoading} ${scheduleSnapshot.error}',
                    ),
                  );
                }

                if (!scheduleSnapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                return StreamBuilder<List<Child>>(
                  stream: childrenStream,
                  builder: (context, childrenSnapshot) {
                    if (childrenSnapshot.hasError) {
                      return Center(
                        child: Text(
                          '${AppStrings.errorLoadingChildren} ${childrenSnapshot.error}',
                        ),
                      );
                    }

                    final allSchedules = scheduleSnapshot.data!;
                    final children = childrenSnapshot.data ?? [];

                    final filteredSchedules =
                        _selectedDay == null
                            ? []
                            : allSchedules
                                .where((s) => isSameDay(s.date, _selectedDay!))
                                .toList();

                    if (_selectedDay == null) {
                      return const Center(child: Text(AppStrings.selectDay));
                    }

                    final slots = _generateTimeSlots(_selectedDay!);

                    return ListView.builder(
                      itemCount: slots.length,
                      itemBuilder: (context, index) {
                        final slot = slots[index];
                        final matchingSchedule = filteredSchedules.firstWhere(
                          (s) => isSameSlot(slot, s.date),
                          orElse:
                              () => Schedule(
                                id:
                                    FirebaseFirestore.instance
                                        .collection('schedules')
                                        .doc()
                                        .id,
                                date: slot,
                                time: '${slot.hour}:00',
                                type: 'individual',
                                maxParticipants: 1,
                                participants: [],
                              ),
                        );

                        final isPast = isPastDay(slot);
                        final isCurrentTimePassed = isTimePassed(slot);
                        final isSlotAvailable =
                            !(isPast || isCurrentTimePassed);

                        // --- Новый компактный UI для свободных слотов ---
                        if (matchingSchedule.participants.isEmpty &&
                            isSlotAvailable) {
                          return Card(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            color: Colors.green[50],
                            child: ListTile(
                              leading: Icon(
                                Icons.access_time,
                                color: Colors.green[700],
                              ),
                              title: Text(
                                '${slot.hour}:00',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green[900],
                                ),
                              ),
                              subtitle: const Text(
                                AppStrings.free,
                                style: TextStyle(
                                  color: Colors.green,
                                  fontSize: 13,
                                ),
                              ),
                              trailing: IconButton(
                                icon: const Icon(
                                  Icons.person_add_alt_1,
                                  color: Colors.blue,
                                ),
                                tooltip: AppStrings.book,
                                onPressed: () async {
                                  try {
                                    if (children.isEmpty) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            AppStrings.addChildFirst,
                                          ),
                                        ),
                                      );
                                      return;
                                    }

                                    final selectedChild =
                                        await showDialog<Child>(
                                          context: context,
                                          builder:
                                              (context) => SimpleDialog(
                                                title: const Text(
                                                  'Выберите ребенка',
                                                ),
                                                children:
                                                    children.map<Widget>((c) {
                                                      return SimpleDialogOption(
                                                        onPressed:
                                                            () => Navigator.pop(
                                                              context,
                                                              c,
                                                            ),
                                                        child: Text(c.name),
                                                      );
                                                    }).toList(),
                                              ),
                                        );

                                    if (selectedChild != null && mounted) {
                                      await db.bookSession(
                                        matchingSchedule.id,
                                        selectedChild.id,
                                        slot,
                                      );
                                    }
                                  } catch (e) {
                                    if (mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            '${AppStrings.error} ${e.toString()}',
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                },
                              ),
                            ),
                          );
                        }
                        // --- Новый компактный UI для занятых слотов ---
                        if (matchingSchedule.participants.isNotEmpty) {
                          return Card(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            color:
                                isSlotAvailable
                                    ? Colors.blue[50]
                                    : Colors.grey[200],
                            child: ListTile(
                              leading: Icon(
                                Icons.event_available,
                                color:
                                    isSlotAvailable
                                        ? Colors.blue[700]
                                        : Colors.grey,
                              ),
                              title: Text(
                                '${slot.hour}:00',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color:
                                      isSlotAvailable
                                          ? Colors.blue[900]
                                          : Colors.grey,
                                ),
                              ),
                              trailing: SizedBox(
                                width: 160,
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children:
                                        matchingSchedule.participants.map<
                                          Widget
                                        >((pid) {
                                          final parts = pid.split('/');
                                          final childId = parts[1];
                                          final child = children.firstWhere(
                                            (c) => c.id == childId,
                                            orElse:
                                                () => Child(
                                                  id: '',
                                                  name: 'Неизвестный ребенок',
                                                  age: 0,
                                                  parentId: '',
                                                  parentFirstName: '',
                                                  parentLastName: '',
                                                  parentPhone: '',
                                                  telegramId: null,
                                                ),
                                          );
                                          return Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 2,
                                            ),
                                            child: Chip(
                                              avatar: CircleAvatar(
                                                backgroundColor:
                                                    Colors.blue[200],
                                                child: Text(
                                                  child.name.isNotEmpty
                                                      ? child.name[0]
                                                      : '?',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ),
                                              label: Text(
                                                child.name,
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                ),
                                              ),
                                              deleteIcon:
                                                  isSlotAvailable &&
                                                          pid ==
                                                              matchingSchedule
                                                                  .participants
                                                                  .first &&
                                                          pid.startsWith(
                                                            '${db.uid}/',
                                                          )
                                                      ? const Icon(Icons.cancel)
                                                      : null,
                                              onDeleted:
                                                  isSlotAvailable &&
                                                          pid ==
                                                              matchingSchedule
                                                                  .participants
                                                                  .first &&
                                                          pid.startsWith(
                                                            '${db.uid}/',
                                                          )
                                                      ? () async {
                                                        try {
                                                          await db
                                                              .cancelBooking(
                                                                matchingSchedule
                                                                    .id,
                                                                pid,
                                                              );
                                                        } catch (e) {
                                                          if (mounted) {
                                                            ScaffoldMessenger.of(
                                                              context,
                                                            ).showSnackBar(
                                                              SnackBar(
                                                                content: Text(
                                                                  '${AppStrings.error} ${e.toString()}',
                                                                ),
                                                              ),
                                                            );
                                                          }
                                                        }
                                                      }
                                                      : null,
                                            ),
                                          );
                                        }).toList(),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }
                        // --- Конец нового UI для занятых слотов ---

                        // Оставляем старый UI для прошедших слотов
                        return Card(
                          margin: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          elevation: 2,
                          color: isSlotAvailable ? null : Colors.grey[200],
                          child: Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${slot.hour}:00',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color:
                                        isSlotAvailable
                                            ? Colors.black
                                            : Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  bool isSameDay(DateTime? a, DateTime b) {
    if (a == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  bool isSameSlot(DateTime slot, DateTime scheduleDate) {
    return slot.hour == scheduleDate.hour &&
        slot.day == scheduleDate.day &&
        slot.month == scheduleDate.month &&
        slot.year == scheduleDate.year;
  }

  bool isPastDay(DateTime day) {
    final today = DateTime.now();
    return day.isBefore(
      today.copyWith(
        hour: 0,
        minute: 0,
        second: 0,
        millisecond: 0,
        microsecond: 0,
      ),
    );
  }

  bool isTimePassed(DateTime slot) {
    final now = DateTime.now();
    return _selectedDay != null &&
        isSameDay(_selectedDay, now) &&
        slot.hour < now.hour;
  }

  String _monthName(int month) {
    switch (month) {
      case 1:
        return 'Январь';
      case 2:
        return 'Февраль';
      case 3:
        return 'Март';
      case 4:
        return 'Апрель';
      case 5:
        return 'Май';
      case 6:
        return 'Июнь';
      case 7:
        return 'Июль';
      case 8:
        return 'Август';
      case 9:
        return 'Сентябрь';
      case 10:
        return 'Октябрь';
      case 11:
        return 'Ноябрь';
      case 12:
        return 'Декабрь';
      default:
        return '';
    }
  }

  String _dayOfWeekName(int weekday) {
    switch (weekday) {
      case 1:
        return 'Пн';
      case 2:
        return 'Вт';
      case 3:
        return 'Ср';
      case 4:
        return 'Чт';
      case 5:
        return 'Пт';
      case 6:
        return 'Сб';
      case 7:
        return 'Вс';
      default:
        return '';
    }
  }

  List<DateTime> _generateTimeSlots(DateTime day) {
    if (day.weekday > 6) return []; // Пропускаем выходные

    final List<DateTime> slots = [];
    const int startHour = 8;
    const int endHour = 19;

    for (int hour = startHour; hour < endHour; hour++) {
      final startTime = DateTime(day.year, day.month, day.day, hour, 0);
      slots.add(startTime);
    }

    return slots;
  }
}
