class User {
  final String id;
  final String name;
  final int avatarIcon;
  final int avatarColor;
  final bool isOnline;
  final bool isWpsActive;
  final String? username;
  final String? ipAddress;
  final int? port;
  final String? profileImagePath;
  final DateTime? profileUpdatedAt;
  final bool isFavorite;
  final String? about;

  User({
    required this.id,
    required this.name,
    required this.avatarIcon,
    required this.avatarColor,
    this.isOnline = false,
    this.isWpsActive = false,
    this.username,
    this.ipAddress,
    this.port,
    this.profileImagePath,
    this.profileUpdatedAt,
    this.isFavorite = false,
    this.about,
  });

  User copyWith({
    String? id,
    String? name,
    int? avatarIcon,
    int? avatarColor,
    bool? isOnline,
    bool? isWpsActive,
    String? username,
    String? ipAddress,
    int? port,
    String? profileImagePath,
    DateTime? profileUpdatedAt,
    bool? isFavorite,
    String? about,
  }) {
    return User(
      id: id ?? this.id,
      name: name ?? this.name,
      avatarIcon: avatarIcon ?? this.avatarIcon,
      avatarColor: avatarColor ?? this.avatarColor,
      isOnline: isOnline ?? this.isOnline,
      isWpsActive: isWpsActive ?? this.isWpsActive,
      username: username ?? this.username,
      ipAddress: ipAddress ?? this.ipAddress,
      port: port ?? this.port,
      profileImagePath: profileImagePath ?? this.profileImagePath,
      profileUpdatedAt: profileUpdatedAt ?? this.profileUpdatedAt,
      isFavorite: isFavorite ?? this.isFavorite,
      about: about ?? this.about,
    );
  }

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'],
      name: json['name'],
      avatarIcon: json['avatarIcon'] ?? 0xe491, // default icon
      avatarColor: json['avatarColor'] ?? 0xFF6750A4, // default color
      isOnline: json['isOnline'] ?? false,
      isWpsActive: json['isWpsActive'] ?? false,
      username: json['username'],
      ipAddress: json['ipAddress'],
      port: json['port'],
      profileImagePath: json['profileImagePath'],
      profileUpdatedAt: json['profileUpdatedAt'] != null
          ? DateTime.parse(json['profileUpdatedAt'])
          : null,
      isFavorite: json['isFavorite'] ?? false,
      about: json['about'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'avatarIcon': avatarIcon,
      'avatarColor': avatarColor,
      'isOnline': isOnline,
      'isWpsActive': isWpsActive,
      'username': username,
      'ipAddress': ipAddress,
      'port': port,
      'profileImagePath': profileImagePath,
      'profileUpdatedAt': profileUpdatedAt?.toIso8601String(),
      'isFavorite': isFavorite,
      'about': about,
    };
  }
}
