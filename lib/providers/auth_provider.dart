import 'package:flutter/foundation.dart';
import '../models/user.dart';
import '../repositories/auth_repository.dart';

class AuthProvider with ChangeNotifier {
  final AuthRepository authRepository;
  AppUser? _user;

  AuthProvider(this.authRepository) {
    // Подписываемся на изменения пользователя
    authRepository.authStateChanges.listen((authState) {
      final user = authState.session?.user;
      if (user == null) {
        _user = null;
      } else {
        _user = AppUser.fromSupabase(user);
      }
      notifyListeners();
    });

    // Инициализируем текущего пользователя
    final currentUser = authRepository.currentUser;
    if (currentUser != null) {
      _user = AppUser.fromSupabase(currentUser);
    }
  }

  AppUser? get user => _user;

  Future<void> signInWithPhoneAndPassword(String phone, String password) async {
    await authRepository.signInWithPhoneAndPassword(phone, password);
  }

  Future<void> registerWithPhoneAndPassword(
    String phone,
    String password,
  ) async {
    await authRepository.registerWithPhoneAndPassword(phone, password);
  }

  Future<void> signOut() async {
    await authRepository.signOut();
    _user = null;
    notifyListeners();
  }
}
