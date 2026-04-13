import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../providers/auth_provider.dart';
import '../services/supabase_service.dart';
import 'auth/auth_wrapper.dart';
import 'barbers_screen.dart';
import 'appointments_screen.dart';
import 'profile_screen.dart';
import 'barber_dashboard.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _userRole;
  bool _isLoadingRole = true;

  @override
  void initState() {
    super.initState();
    _loadUserRole();
  }

  Future<void> _loadUserRole() async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final user = authProvider.user;
      if (user != null) {
        final supabase = SupabaseService(Supabase.instance.client);
        // Проверяем, есть ли профиль мастера
        final barber = await supabase.getBarberProfile(user.id);
        if (barber != null) {
          setState(() {
            _userRole = 'barber';
            _isLoadingRole = false;
          });
          return;
        }
        // Проверяем, есть ли профиль клиента
        final client = await supabase.getClientProfile(user.id);
        if (client != null) {
          setState(() {
            _userRole = 'client';
            _isLoadingRole = false;
          });
          return;
        }
      }
      setState(() {
        _userRole = 'client'; // По умолчанию клиент
        _isLoadingRole = false;
      });
    } catch (e) {
      setState(() {
        _userRole = 'client'; // По умолчанию клиент при ошибке
        _isLoadingRole = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingRole) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    // Если мастер - показываем панель мастера
    if (_userRole == 'barber') {
      return const BarberDashboard();
    }

    // Если клиент - показываем экран для клиента
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final actionButtonStyle = ElevatedButton.styleFrom(
      fixedSize: const Size(240, 52),
      backgroundColor: Colors.indigo,
      foregroundColor: Colors.white,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('TrimTime'),
        actions: [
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
          ),
          IconButton(
            icon: const Icon(Icons.exit_to_app),
            onPressed: () async {
              await authProvider.signOut();
              if (context.mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const AuthWrapper()),
                  (route) => false,
                );
              }
            },
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.content_cut,
              size: 80,
              color: Colors.indigo,
            ),
            const SizedBox(height: 24),
            const Text(
              'Добро пожаловать в TrimTime',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 48),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const BarbersScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.people),
              label: const Text('Выбрать мастера'),
              style: actionButtonStyle,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AppointmentsScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.calendar_today),
              label: const Text('Мои записи'),
              style: actionButtonStyle,
            ),
          ],
        ),
      ),
    );
  }
}
