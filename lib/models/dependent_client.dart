import 'package:flutter/material.dart';

class DependentClient {
  final String id;
  final String parentClientId;
  final String name;
  final String? phone;
  final String? relationship;
  final String? notes;

  DependentClient({
    required this.id,
    required this.parentClientId,
    required this.name,
    this.phone,
    this.relationship,
    this.notes,
  });

  factory DependentClient.fromMap(Map<String, dynamic> data) {
    return DependentClient(
      id: data['id'] as String,
      parentClientId: data['parent_client_id'] as String,
      name: data['name'] as String,
      phone: data['phone'] as String?,
      relationship: data['relationship'] as String?,
      notes: data['notes'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'parent_client_id': parentClientId,
      'name': name,
      'phone': phone,
      'relationship': relationship,
      'notes': notes,
    };
  }

  String get relationshipLabel {
    switch (relationship?.toLowerCase()) {
      case 'child':
      case 'ребенок':
        return 'Ребенок';
      case 'spouse':
      case 'супруг':
        return 'Супруг(а)';
      case 'parent':
      case 'родитель':
        return 'Родитель';
      case 'relative':
      case 'родственник':
        return 'Родственник';
      case 'friend':
      case 'друг':
        return 'Друг';
      default:
        return relationship ?? 'Другой';
    }
  }

  IconData get relationshipIcon {
    switch (relationship?.toLowerCase()) {
      case 'child':
      case 'ребенок':
        return Icons.child_care;
      case 'spouse':
      case 'супруг':
        return Icons.favorite;
      case 'parent':
      case 'родитель':
        return Icons.elderly;
      case 'relative':
      case 'родственник':
        return Icons.people;
      case 'friend':
      case 'друг':
        return Icons.person;
      default:
        return Icons.person_outline;
    }
  }
}

