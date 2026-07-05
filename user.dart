class AppUser {
  final String uid;
  final String email;
  final String? displayName;
  final String? profilePictureUrl;
  final String? name;
  final String? phone;
  final String role;

  AppUser({
    required this.uid,
    required this.email,
    this.displayName,
    this.profilePictureUrl,
    this.name,
    this.phone,
    this.role = 'User',
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      uid: json['uid'],
      email: json['email'],
      displayName: json['displayName'],
      profilePictureUrl: json['profilePictureUrl'],
      name: json['name'],
      phone: json['phone'],
      role: json['role'] ?? 'User',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'email': email,
      'displayName': displayName,
      'profilePictureUrl': profilePictureUrl,
      'name': name,
      'phone': phone,
      'role': role,
    };
  }
}
