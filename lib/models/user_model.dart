import 'package:cloud_firestore/cloud_firestore.dart';

/// Modelo que representa a un usuario (comprador o vendedor) dentro de Firestore (`users`).
class UserModel {
  final String uid;
  final String name;
  final String email;
  final String? photoUrl;
  final String? phone;
  final String? bio;
  final String? address;
  final bool isSeller; // Indica si el usuario ya activó su tienda para publicar productos
  final String? storeName; // Nombre público de su tienda o marca
  final DateTime createdAt;

  UserModel({
    required this.uid,
    required this.name,
    required this.email,
    this.photoUrl,
    this.phone,
    this.bio,
    this.address,
    this.isSeller = false,
    this.storeName,
    required this.createdAt,
  });

  /// Convierte el objeto en un mapa compatible con Cloud Firestore.
  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'photoUrl': photoUrl,
      'phone': phone,
      'bio': bio,
      'address': address,
      'isSeller': isSeller,
      'storeName': storeName,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  /// Reconstruye un `UserModel` a partir de un documento leído de Firestore.
  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map['uid'] ?? '',
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      photoUrl: map['photoUrl'],
      phone: map['phone'],
      bio: map['bio'],
      address: map['address'],
      isSeller: map['isSeller'] ?? false,
      storeName: map['storeName'],
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
