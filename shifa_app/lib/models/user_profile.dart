class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    id: json['id'].toString(),
    name: json['name'] as String,
    email: json['email'] as String,
    role: json['role'] as String,
  );

  final String id;
  final String name;
  final String email;
  final String role;
}

class AuthCredentials {
  const AuthCredentials({required this.token, required this.user});

  final String token;
  final UserProfile user;
}
