import 'package:firebase_auth/firebase_auth.dart'; // содержит класс User

class AppUser {
  final String id;
  final String email;

  AppUser({required this.id, required this.email});

  factory AppUser.fromFirebase(User firebaseUser) {
    return AppUser(
      id: firebaseUser.uid,
      email: firebaseUser.email ?? '',
    );
  }
}
