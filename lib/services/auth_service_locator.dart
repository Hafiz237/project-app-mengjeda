import 'auth_service.dart';
import 'firebase_auth_service.dart';

class AuthServiceLocator {
  static AuthService instance = FirebaseAuthService();
}