import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../models/user.dart';
import '../repositories/auth_repository.dart';

class AuthProvider with ChangeNotifier {
  final AuthRepository authRepository;
  AppUser? _user;

  AuthProvider(this.authRepository) {
    // Подписываемся на изменения пользователя
    authRepository.authStateChanges.listen((firebaseUser) async {
      if (firebaseUser == null) {
        _user = null;
      } else {
        _user = AppUser.fromFirebase(firebaseUser);
      }
      notifyListeners();
    });
  }

  AppUser? get user => _user;

  Future<void> signInWithEmailAndPassword(String email, String password) async {
    await authRepository.signInWithEmailAndPassword(email, password);
  }

  Future<void> registerWithEmailAndPassword(
    String email,
    String password,
  ) async {
    await authRepository.registerWithEmailAndPassword(email, password);
  }

  Future<void> signOut() async {
    await authRepository.signOut();
    _user = null;
    notifyListeners();
  }
}
