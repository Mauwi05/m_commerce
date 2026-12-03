import 'package:cloud_firestore/cloud_firestore.dart';

/// Modelo de datos que representa a un usuario registrado en la colección `users` de Firestore.
class UserModel {
  // Identificador único generado por Firebase Authentication.
  final String uid;
  // Nombre visible del usuario en su perfil y en los chats de compra.
  final String name;
  // Correo electrónico de inicio de sesión.
  final String email;
  // URL pública de su foto de perfil alojada en Cloudinary o Google (opcional).
  final String? photoUrl;
  // Teléfono de contacto usado para autocompletar el Checkout (opcional).
  final String? phone;
  // Descripción corta mostrada en su tarjeta de perfil (opcional).
  final String? bio;
  // Dirección predeterminada de entrega para autocompletar compras (opcional).
  final String? address;
  // Bandera que define su rol: `false` = solo Comprador, `true` = Vendedor con tienda activa.
  final bool isSeller;
  // Nombre comercial de la tienda o marca cuando `isSeller` es `true`.
  final String? storeName;
  // Fecha exacta en que se creó la cuenta.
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

  /// Convierte la instancia de Dart en un `Map` JSON/Firestore para guardarla en la nube.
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

  /// Construye un `UserModel` seguro a partir del mapa leído desde un documento de Firestore.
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
