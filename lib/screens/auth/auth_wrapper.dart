import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart'
    hide AuthProvider; // ✅ Скрыли конфликтующий AuthProvider
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../home_screen.dart';
import 'login_screen.dart';

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);

    return StreamBuilder<User?>(
      stream: authProvider.authRepository.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.active) {
          final firebaseUser = snapshot.data;

          if (firebaseUser == null) {
            return const LoginScreen();
          }

          return const HomeScreen();
        }

        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      },
    );
  }
}
