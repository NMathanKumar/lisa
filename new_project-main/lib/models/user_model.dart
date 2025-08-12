/// Model representing a technician user in the system
class UserModel {
  final String? id;
  final String? fullName;
  final String? phone;
  final String? email;
  final String? streetAddress;
  final String? city;
  final String? state;
  final String? pincode;
  final List<String>? skills;
  final String? profileImagePath;
  final bool? profileCompleted;
  final String? createdAt;
  final String? updatedAt;

  UserModel({
    this.id,
    this.fullName,
    this.phone,
    this.email,
    this.streetAddress,
    this.city,
    this.state,
    this.pincode,
    this.skills,
    this.profileImagePath,
    this.profileCompleted,
    this.createdAt,
    this.updatedAt,
  });

  factory UserModel.fromMap(Map<String, dynamic> map, String id) {
    return UserModel(
      id: id,
      fullName: map['fullName'],
      phone: map['phone'],
      email: map['email'],
      streetAddress: map['streetAddress'],
      city: map['city'],
      state: map['state'],
      pincode: map['pincode'],
      skills: map['skills'] != null ? List<String>.from(map['skills']) : null,
      profileImagePath: map['profileImagePath'],
      profileCompleted: map['profileCompleted'] ?? false,
      createdAt: map['createdAt'],
      updatedAt: map['updatedAt'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'fullName': fullName,
      'phone': phone,
      'email': email,
      'streetAddress': streetAddress,
      'city': city,
      'state': state,
      'pincode': pincode,
      'skills': skills,
      'profileImagePath': profileImagePath,
      'profileCompleted': profileCompleted,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }

  UserModel copyWith({
    String? id,
    String? fullName,
    String? phone,
    String? email,
    String? streetAddress,
    String? city,
    String? state,
    String? pincode,
    List<String>? skills,
    String? profileImagePath,
    bool? profileCompleted,
    String? createdAt,
    String? updatedAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      streetAddress: streetAddress ?? this.streetAddress,
      city: city ?? this.city,
      state: state ?? this.state,
      pincode: pincode ?? this.pincode,
      skills: skills ?? this.skills,
      profileImagePath: profileImagePath ?? this.profileImagePath,
      profileCompleted: profileCompleted ?? this.profileCompleted,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
} 