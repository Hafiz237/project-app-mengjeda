import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_user.dart';
import 'auth_service.dart';

class FirebaseAuthService implements AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  Future<AuthResult> register({
    required String nama,
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final uid = credential.user!.uid;

      await _firestore.collection('users').doc(uid).set({
        'nama': nama,
        'email': email,
        'createdAt': FieldValue.serverTimestamp(),
      });

      final user = AppUser(id: uid, nama: nama, email: email);
      return AuthResult(success: true, user: user);
    } on FirebaseAuthException catch (e) {
      String message = 'Pendaftaran gagal';
      if (e.code == 'weak-password') {
        message = 'Password terlalu lemah (minimal 6 karakter).';
      } else if (e.code == 'email-already-in-use') {
        message = 'Email sudah terdaftar. Silakan login.';
      } else if (e.code == 'invalid-email') {
        message = 'Format email tidak valid.';
      }
      return AuthResult(success: false, message: message);
    } catch (e) {
      return AuthResult(success: false, message: 'Terjadi kesalahan sistem');
    }
  }

  @override
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final uid = credential.user!.uid;
      final doc = await _firestore.collection('users').doc(uid).get();
      final nama = doc.data()?['nama'] as String? ?? 'Pengguna';

      final user = AppUser(id: uid, nama: nama, email: email);
      return AuthResult(success: true, user: user);
    } on FirebaseAuthException catch (e) {
      String message = 'Login gagal';
      if (e.code == 'user-not-found') {
        message = 'Akun tidak ditemukan. Silakan daftar.';
      } else if (e.code == 'wrong-password') {
        message = 'Password salah.';
      } else if (e.code == 'invalid-email') {
        message = 'Format email tidak valid.';
      } else if (e.code == 'invalid-credential') {
        message = 'Email atau password salah.';
      }
      return AuthResult(success: false, message: message);
    } catch (e) {
      return AuthResult(success: false, message: 'Terjadi kesalahan sistem');
    }
  }

  @override
  Future<void> logout() async {
    await _auth.signOut();
  }

  @override
  Future<AppUser?> getCurrentUser() async {
    final firebaseUser = _auth.currentUser;
    if (firebaseUser == null) return null;

    try {
      final doc =
          await _firestore.collection('users').doc(firebaseUser.uid).get();
      final nama = doc.data()?['nama'] as String? ?? 'Pengguna';
      return AppUser(
        id: firebaseUser.uid,
        nama: nama,
        email: firebaseUser.email ?? '',
      );
    } catch (_) {
      return AppUser(
        id: firebaseUser.uid,
        nama: 'Pengguna',
        email: firebaseUser.email ?? '',
      );
    }
  }

  @override
  Future<bool> isLoggedIn() async {
    return _auth.currentUser != null;
  }
}