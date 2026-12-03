import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

import '../models/user_model.dart';

/// Servicio encargado de hablar directamente con Firebase Auth, Google Sign-In y la colección `users`.
class AuthService {
  // Cliente de autenticación de Firebase (maneja tokens, sesiones y contraseñas).
  final FirebaseAuth _auth = FirebaseAuth.instance;
  // Cliente de base de datos NoSQL Cloud Firestore (donde vive la colección `users`).
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  // Bandera para asegurar que `GoogleSignIn.instance.initialize()` solo se llame una vez en móvil.
  bool _isGoogleSignInInitialized = false;

  /// Escucha en tiempo real cambios en la sesión de Firebase Auth.
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Devuelve el usuario autenticado actualmente en Firebase Auth (o `null`).
  User? get currentUser => _auth.currentUser;

  /// Inicializa el cliente nativo de Google Sign-In una sola vez (requerido en google_sign_in v7.x).
  Future<void> _ensureGoogleSignInInitialized() async {
    if (!_isGoogleSignInInitialized) {
      await GoogleSignIn.instance.initialize();
      _isGoogleSignInInitialized = true;
    }
  }

  /// 1. Registra un usuario nuevo con correo y contraseña y crea su perfil en Firestore.
  Future<UserModel?> registerWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    final UserCredential credential = await _auth
        .createUserWithEmailAndPassword(
          email: email.trim(),
          password: password.trim(),
        );

    final User? user = credential.user;
    if (user == null) return null;

    await user.updateDisplayName(name.trim());

    final newUser = UserModel(
      uid: user.uid,
      name: name.trim(),
      email: email.trim(),
      photoUrl: user.photoURL,
      isSeller: false,
      createdAt: DateTime.now(),
    );

    await _firestore.collection('users').doc(user.uid).set(newUser.toMap());
    return newUser;
  }

  /// 2. Inicia sesión con correo y contraseña y recupera su información desde Firestore.
  Future<UserModel?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final UserCredential credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password.trim(),
    );

    final User? user = credential.user;
    if (user == null) return null;

    return await getUserData(user.uid);
  }

  /// 3. Inicia sesión con Google tanto en Web (Popup) como en Android/iOS.
  Future<UserModel?> signInWithGoogle() async {
    UserCredential credential;

    if (kIsWeb) {
      // En Web fuerza el selector de cuentas para no reutilizar la cuenta previa sin preguntar.
      final GoogleAuthProvider googleProvider = GoogleAuthProvider();
      googleProvider.setCustomParameters({'prompt': 'select_account'});
      credential = await _auth.signInWithPopup(googleProvider);
    } else {
      await _ensureGoogleSignInInitialized();

      final GoogleSignInAccount googleUser;
      try {
        googleUser = await GoogleSignIn.instance.authenticate();
      } on GoogleSignInException catch (e) {
        // Si el usuario cierra la ventana de selección sin elegir cuenta, cancela limpiamente.
        if (e.code == GoogleSignInExceptionCode.canceled) {
          return null;
        }
        rethrow;
      }

      // Obtiene el idToken de Google para autenticar la credencial en Firebase.
      final GoogleSignInAuthentication googleAuth = googleUser.authentication;

      final OAuthCredential oauthCredential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );

      credential = await _auth.signInWithCredential(oauthCredential);
    }

    final User? user = credential.user;
    if (user == null) return null;

    // Si el usuario ya existe en Firestore, devuelve sus datos; si es su primera vez, crea el documento.
    final docRef = _firestore.collection('users').doc(user.uid);
    final docSnap = await docRef.get();

    if (docSnap.exists && docSnap.data() != null) {
      return UserModel.fromMap(docSnap.data()!);
    } else {
      final newUser = UserModel(
        uid: user.uid,
        name: user.displayName ?? 'Usuario',
        email: user.email ?? '',
        photoUrl: user.photoURL,
        isSeller: false,
        createdAt: DateTime.now(),
      );
      await docRef.set(newUser.toMap());
      return newUser;
    }
  }

  /// 4. Consulta los datos completos del usuario desde la colección `users`.
  Future<UserModel?> getUserData(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    if (doc.exists && doc.data() != null) {
      return UserModel.fromMap(doc.data()!);
    }
    return null;
  }

  /// 5. Convierte una cuenta de comprador en vendedor asignándole el nombre de su tienda.
  Future<void> activateSellerMode({
    required String uid,
    required String storeName,
  }) async {
    await _firestore.collection('users').doc(uid).update({
      'isSeller': true,
      'storeName': storeName.trim(),
    });
  }

  /// 6. Actualiza los campos editables del perfil tanto en Firestore como en Firebase Auth.
  Future<void> updateUserProfile({
    required String uid,
    required String name,
    String? photoUrl,
    String? phone,
    String? bio,
    String? address,
    String? storeName,
  }) async {
    final Map<String, dynamic> updates = {
      'name': name.trim(),
      'phone': phone?.trim().isEmpty == true ? null : phone?.trim(),
      'bio': bio?.trim().isEmpty == true ? null : bio?.trim(),
      'address': address?.trim().isEmpty == true ? null : address?.trim(),
    };

    if (photoUrl != null) {
      updates['photoUrl'] = photoUrl;
    }

    if (storeName != null && storeName.trim().isNotEmpty) {
      updates['storeName'] = storeName.trim();
    }

    await _firestore.collection('users').doc(uid).update(updates);

    // Sincroniza también los metadatos básicos del usuario en Firebase Auth.
    final user = _auth.currentUser;
    if (user != null) {
      await user.updateDisplayName(name.trim());
      if (photoUrl != null) {
        await user.updatePhotoURL(photoUrl);
      }
    }
  }

  /// 7. Envía un correo oficial de Firebase con enlace seguro para restablecer la contraseña.
  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  /// 8. Cierra la sesión actual en Firebase y revoca la caché de Google en dispositivos móviles.
  Future<void> signOut() async {
    if (!kIsWeb) {
      try {
        await _ensureGoogleSignInInitialized();
        await GoogleSignIn.instance.signOut();
        await GoogleSignIn.instance.disconnect();
      } catch (_) {}
    }
    await _auth.signOut();
  }
}
