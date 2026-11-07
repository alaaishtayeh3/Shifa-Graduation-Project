class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone,
    this.dateOfBirth,
    this.avatarUrl,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    id: json['id'].toString(),
    name: json['name'] as String,
    email: json['email'] as String,
    role: json['role'] as String,
    phone: json['phone'] as String?,
    dateOfBirth: json['dateOfBirth'] as String?,
    avatarUrl: json['avatarUrl'] as String?,
  );

  final String id;
  final String name;
  final String email;
  final String role;
  final String? phone;
  final String? dateOfBirth;
  final String? avatarUrl;
}

class AuthCredentials {
  const AuthCredentials({required this.token, required this.user});

  final String token;
  final UserProfile user;
}
