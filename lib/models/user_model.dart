import 'package:cloud_firestore/cloud_firestore.dart';
import '../config/admin_config.dart';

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
  // Bandera que define su rol comercial: `false` = solo Comprador, `true` = Vendedor con tienda activa.
  final bool isSeller;
  // Bandera exclusiva del Administrador oficial que recibe todos los pedidos/chats del Custom Lab.
  final bool isAdmin;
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
    this.isAdmin = false,
    this.storeName,
    required this.createdAt,
  });

  /// Lista de identificadores de vendedor asociados a este usuario.
  /// Si es el Administrador, incluye tanto su `uid` personal como el ID exclusivo del Custom Lab.
  List<String> get sellerIdentities {
    final ids = <String>{
      if (uid.isNotEmpty) uid,
      if (isAdmin) AdminConfig.customLabSellerId,
    };
    return ids.toList();
  }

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
      'isAdmin': isAdmin,
      'storeName': storeName,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  /// Construye un `UserModel` seguro a partir del mapa leído desde un documento de Firestore.
  factory UserModel.fromMap(Map<String, dynamic> map) {
    final parsedEmail = (map['email'] ?? '').toString();
    final adminFlag =
        (map['isAdmin'] == true) || AdminConfig.isAdminEmail(parsedEmail);

    return UserModel(
      uid: map['uid'] ?? '',
      name: map['name'] ?? '',
      email: parsedEmail,
      photoUrl: map['photoUrl'],
      phone: map['phone'],
      bio: map['bio'],
      address: map['address'],
      isSeller: adminFlag ? true : (map['isSeller'] ?? false),
      isAdmin: adminFlag,
      storeName: map['storeName'] ??
          (adminFlag ? AdminConfig.customLabStoreName : null),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
