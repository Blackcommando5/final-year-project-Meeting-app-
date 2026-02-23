class UserModel {
  final String userId;
  final String name;
  final String email;
  final String profilePic;
  final DateTime createdAt;
  final DateTime lastSeen;

  UserModel({
    required this.userId,
    required this.name,
    required this.email,
    required this.profilePic,
    required this.createdAt,
    required this.lastSeen,
  });

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
