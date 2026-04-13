class Barber {
  final String id;
  final String name;
  final String? specialization;
  final String? phone;
  final String? email;
  final String? avatarUrl;

  Barber({
    required this.id,
    required this.name,
    this.specialization,
    this.phone,
    this.email,
    this.avatarUrl,
  });

  factory Barber.fromMap(Map<String, dynamic> data) {
    return Barber(
      id: data['id'] as String,
      name: data['name'] as String,
      specialization: data['specialization'] as String?,
      phone: data['phone'] as String?,
      email: data['email'] as String?,
      avatarUrl: data['avatar_url'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'specialization': specialization,
      'phone': phone,
      'email': email,
      'avatar_url': avatarUrl,
    };
  }
}
