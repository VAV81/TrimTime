import 'package:cloud_firestore/cloud_firestore.dart';

class Child {
  final String id;
  final String parentId;
  final String name;
  final int age;
  final String? diagnosis;
  final String parentFirstName;
  final String parentLastName;
  final String parentPhone;
  final String? telegramId;

  Child({
    required this.id,
    required this.parentId,
    required this.name,
    required this.age,
    this.diagnosis,
    required this.parentFirstName,
    required this.parentLastName,
    required this.parentPhone,
    this.telegramId,
  });

  factory Child.fromMap(Map<String, dynamic> data, String id) {
    return Child(
      id: id,
      parentId: data['parentId'],
      name: data['name'],
      age: data['age'],
      diagnosis: data['diagnosis'],
      parentFirstName: data['parentFirstName'],
      parentLastName: data['parentLastName'],
      parentPhone: data['parentPhone'],
      telegramId: data['telegramId'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'parentId': parentId,
      'name': name,
      'age': age,
      'diagnosis': diagnosis,
      'parentFirstName': parentFirstName,
      'parentLastName': parentLastName,
      'parentPhone': parentPhone,
      'telegramId': telegramId,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}
