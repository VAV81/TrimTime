import 'package:supabase_flutter/supabase_flutter.dart';
import '../utils/phone_utils.dart';

class AuthRepository {
  final SupabaseClient _supabase;

  AuthRepository(this._supabase);

  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;

  User? get currentUser => _supabase.auth.currentUser;

  /// Вход по номеру телефона и паролю
  /// Создает временный email из телефона для Supabase Auth
  Future<void> signInWithPhoneAndPassword(String phone, String password) async {
    final email = PhoneUtils.createTempEmail(phone);
    await _supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  /// Регистрация по номеру телефона и паролю
  /// Создает временный email из телефона для Supabase Auth
  Future<void> registerWithPhoneAndPassword(
    String phone,
    String password,
  ) async {
    final email = PhoneUtils.createTempEmail(phone);
    await _supabase.auth.signUp(
      email: email,
      password: password,
    );
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }
}
