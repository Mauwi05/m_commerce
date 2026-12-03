import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/cloudinary_service.dart';

/// Gestor de estado (`ChangeNotifier`) de la sesión y perfil del usuario.
/// Conecta la interfaz visual con `AuthService` y `CloudinaryService`.
class AuthProvider extends ChangeNotifier {
  // Instancia del servicio de Firebase Auth / Firestore para usuarios.
  final AuthService _authService = AuthService();
  // Instancia del servicio de Cloudinary para subir fotos de perfil (avatares).
  final CloudinaryService _cloudinaryService = CloudinaryService();

  // Almacena los datos completos del usuario logueado actualmente (`null` si no ha iniciado sesión).
  UserModel? _user;
  // Indica si hay una operación en curso (login, registro, guardar perfil) para bloquear botones y mostrar spinners.
  bool _isLoading = false;
  // Indica si la app apenas está revisando la sesión persistida al arrancar por primera vez.
  bool _isInitializing = true;
  // Guarda el último mensaje de error legible para mostrarlo en un `SnackBar`.
  String? _errorMessage;

  // Getters públicos de solo lectura para que las pantallas consulten el estado sin modificarlo directamente.
  UserModel? get user => _user;
  bool get isLoading => _isLoading;
  bool get isInitializing => _isInitializing;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _user != null;

  /// Al crearse el Provider en `main.dart`, verifica inmediatamente si ya había sesión abierta.
  AuthProvider() {
    _checkCurrentSession();
  }

  /// Si Firebase Auth recuerda a un usuario previo, descarga su documento actualizado desde Firestore.
  Future<void> _checkCurrentSession() async {
    final currentUser = _authService.currentUser;
    if (currentUser != null) {
      _user = await _authService.getUserData(currentUser.uid);
    }
    _isInitializing = false;
    notifyListeners();
  }

  /// Borra el mensaje de error activo (ej. al cambiar entre modo Login y Registro).
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Autentica al usuario con correo y contraseña.
  Future<bool> signInWithEmail(String email, String password) async {
    return _runAuthAction(() async {
      _user = await _authService.signInWithEmail(
        email: email,
        password: password,
      );
    });
  }

  /// Crea una cuenta nueva y registra su documento inicial en Firestore.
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

  /// Inicia sesión con cuenta de Google tanto en navegador Web como en Android.
  Future<bool> signInWithGoogle() async {
    return _runAuthAction(() async {
      _user = await _authService.signInWithGoogle();
    });
  }

  /// Solicita a Firebase el envío de un correo de recuperación de contraseña sin requerir sesión activa.
  Future<bool> resetPassword(String email) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authService.sendPasswordResetEmail(email);
      return true;
    } on FirebaseAuthException catch (e) {
      _errorMessage = _mapFirebaseError(e.code);
      return false;
    } catch (e) {
      _errorMessage = 'No se pudo enviar el correo: $e';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Activa el Modo Vendedor asignando el nombre de tienda y recarga `_user` para refrescar el Perfil.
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

  /// Actualiza foto de perfil (subiéndola a Cloudinary) y datos personales del usuario.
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
      // Conserva la foto anterior salvo que el usuario haya seleccionado una nueva imagen.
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

  /// Cierra la sesión destruyendo credenciales locales y asegurando en `finally` regresar al Login.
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

  /// Método auxiliar reutilizable que centraliza `_isLoading`, `try/catch` y `notifyListeners()`.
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

  /// Convierte códigos de error en inglés de Firebase Auth a mensajes claros para el usuario.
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
      case 'too-many-requests':
        return 'Demasiados intentos. Intenta de nuevo en unos minutos.';
      default:
        return 'Error de autenticación ($code).';
    }
  }
}
