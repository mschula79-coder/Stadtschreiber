class UserProfile {
  final String id;
  final String username;
  final String email;
  final String role;

  const UserProfile({
    required this.id,
    required this.username,
    required this.email,
    required this.role,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      username: json['username']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? 'user',
    );
  }

  bool get isAdmin => role == 'admin';

  bool get isEditor => role == 'editor' || role == 'admin';

  bool get isLocalGuide =>
      role == 'local_guide' || role == 'editor' || role == 'admin';

  bool get isUser => role == 'user' ||role == 'local_guide' || role == 'editor' || role == 'admin';

  bool get isGuest => role == 'guest';
}
