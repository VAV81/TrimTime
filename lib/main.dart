import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'package:intl/date_symbol_data_local.dart';

// Скрываем конфликтующий AuthProvider из Firebase
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'screens/auth/auth_wrapper.dart';
import 'providers/auth_provider.dart';
import 'repositories/auth_repository.dart';
import 'services/database_service.dart';
import 'services/notification_service.dart';
import 'screens/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SplashApp());
}

class SplashApp extends StatelessWidget {
  const SplashApp({super.key});

  Future<Widget> _initApp() async {
    await Firebase.initializeApp();
    await initializeDateFormatting('ru_RU', null);

    // Инициализируем напоминания для существующих занятий
    try {
      await NotificationService.scheduleAllFutureReminders();
    } catch (e) {
      print('Ошибка инициализации напоминаний: $e');
    }

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create:
              (_) => AuthProvider(
                AuthRepository(
                  FirebaseAuth.instance,
                  const FlutterSecureStorage(),
                ),
              ),
        ),
        ProxyProvider<AuthProvider, DatabaseService>(
          update:
              (_, authProvider, __) =>
                  DatabaseService(uid: authProvider.user?.id ?? ''),
        ),
      ],
      child: const MyApp(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ЛогоСфера',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: FutureBuilder<Widget>(
        future: _initApp(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done &&
              snapshot.hasData) {
            return snapshot.data!;
          }
          return const SplashScreen();
        },
      ),
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ЛогоСфера',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const AuthWrapper(),
    );
  }
}
