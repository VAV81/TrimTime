class Client {
  final String id;
  final String name;
  final String phone;
  final String? email;
  final String? avatarUrl;

  Client({
    required this.id,
    required this.name,
    required this.phone,
    this.email,
    this.avatarUrl,
  });

  factory Client.fromMap(Map<String, dynamic> data) {
    return Client(
      id: data['id'] as String,
      name: data['name'] as String,
      phone: data['phone'] as String,
      email: data['email'] as String?,
      avatarUrl: data['avatar_url'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'email': email,
      'avatar_url': avatarUrl,
    };
  }
}
