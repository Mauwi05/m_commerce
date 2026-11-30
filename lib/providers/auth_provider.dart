import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/cloudinary_service.dart';

/// Provider global que gestiona la sesión activa, la edición de perfil y el Modo Vendedor.
class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();
  final CloudinaryService _cloudinaryService = CloudinaryService();

  UserModel? _user;
  bool _isLoading = false;
  bool _isInitializing = true;
  String? _errorMessage;

  UserModel? get user => _user;
  bool get isLoading => _isLoading;
  bool get isInitializing => _isInitializing;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _user != null;

  AuthProvider() {
    _checkCurrentSession();
  }

  /// Verifica al arrancar la app si ya existía una sesión abierta en Firebase.
  Future<void> _checkCurrentSession() async {
    final currentUser = _authService.currentUser;
    if (currentUser != null) {
      _user = await _authService.getUserData(currentUser.uid);
    }
    _isInitializing = false;
    notifyListeners();
  }

  /// Limpia cualquier mensaje de error previo en la interfaz.
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Inicia sesión con correo y contraseña.
  Future<bool> signInWithEmail(String email, String password) async {
    return _runAuthAction(() async {
      _user = await _authService.signInWithEmail(
        email: email,
        password: password,
      );
    });
  }

  /// Registra una cuenta nueva con correo y contraseña.
  Future<bool> registerWithEmail(
    String name,
    String email,
    String password,
  ) async {
    return _runAuthAction(() async {
      _user = await _authService.registerWithEmail(
        name: name,
        email: email,
        password: password,
      );
    });
  }

  /// Inicia sesión con Google (Web o Móvil).
  Future<bool> signInWithGoogle() async {
    return _runAuthAction(() async {
      _user = await _authService.signInWithGoogle();
    });
  }

  /// Activa el rol de vendedor en Firestore y refresca el usuario en memoria.
  Future<bool> activateSellerMode(String storeName) async {
    if (_user == null) return false;
    return _runAuthAction(() async {
      await _authService.activateSellerMode(
        uid: _user!.uid,
        storeName: storeName,
      );
      _user = await _authService.getUserData(_user!.uid);
    });
  }

  /// Sube el nuevo avatar a Cloudinary (si se eligió uno) y actualiza los datos del perfil.
  Future<bool> updateProfile({
    required String name,
    XFile? newPhoto,
    String? phone,
    String? bio,
    String? address,
    String? storeName,
  }) async {
    if (_user == null) return false;
    return _runAuthAction(() async {
      String? photoUrl = _user!.photoUrl;

      if (newPhoto != null) {
        photoUrl = await _cloudinaryService.uploadXFile(
          newPhoto,
          category: 'avatars',
        );
      }

      await _authService.updateUserProfile(
        uid: _user!.uid,
        name: name,
        photoUrl: photoUrl,
        phone: phone,
        bio: bio,
        address: address,
        storeName: storeName,
      );

      _user = await _authService.getUserData(_user!.uid);
    });
  }

  /// Cierra sesión asegurando en `finally` que `_user` quede en `null` para regresar al Login.
  Future<void> signOut() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authService.signOut();
    } catch (e) {
      _errorMessage = 'Error al cerrar sesión: $e';
    } finally {
      _user = null;
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Envuelve acciones asíncronas manejando el estado de carga y errores de Firebase.
  Future<bool> _runAuthAction(Future<void> Function() action) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await action();
      return _user != null;
    } on FirebaseAuthException catch (e) {
      _errorMessage = _mapFirebaseError(e.code);
      return false;
    } catch (e) {
      _errorMessage = 'Ocurrió un error inesperado: $e';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Traduce los códigos técnicos de Firebase Auth a mensajes legibles para el usuario.
  String _mapFirebaseError(String code) {
    switch (code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Correo o contraseña incorrectos.';
      case 'email-already-in-use':
        return 'Este correo ya está registrado.';
      case 'weak-password':
        return 'La contraseña debe tener al menos 6 caracteres.';
      case 'invalid-email':
        return 'El formato del correo no es válido.';
      default:
        return 'Error de autenticación ($code).';
    }
  }
}
