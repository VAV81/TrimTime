import 'package:supabase_flutter/supabase_flutter.dart' show User;

class AppUser {
  final String id;
  final String email;

  AppUser({required this.id, required this.email});

  factory AppUser.fromSupabase(User supabaseUser) {
    return AppUser(
      id: supabaseUser.id,
      email: supabaseUser.email ?? '',
    );
  }
}
