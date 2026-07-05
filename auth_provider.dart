import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user.dart';
import '../services/domain_api_service.dart';

class AuthProvider with ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  AppUser? _user;
  String? _role;
  bool _useFirebase = true; // Flag to switch between Firebase and local storage
  bool _hasAccount = false;
  bool _isLoggedIn = false;
  bool _isInitialized = false;

  AppUser? get user => _user;
  AppUser? get currentUser => _user;
  bool get hasAccount => _hasAccount;
  bool get isLoggedIn => _isLoggedIn;
  bool get isInitialized => _isInitialized;
  String? get role => _role;

  AuthProvider() {
    _init();
  }

  Future<void> _init() async {
    await _loadUserFromLocalStorage();
    
    // Always force logout on init - user must login every time
    // But we keep _hasAccount to show login screen instead of signup
    _isLoggedIn = false;
    
    _auth.authStateChanges().listen(_onAuthStateChanged);
    _isInitialized = true;
    notifyListeners();
  }

  void _onAuthStateChanged(User? firebaseUser) {
    if (firebaseUser != null && _useFirebase) {
      _user = AppUser(
        uid: firebaseUser.uid,
        email: firebaseUser.email ?? '',
        name: firebaseUser.displayName ?? firebaseUser.email?.split('@')[0] ?? '',
        phone: firebaseUser.phoneNumber,
        role: 'User', // Default role, can be updated from Firestore if needed
      );
      _role = 'User';
      _hasAccount = true;
      // _isLoggedIn = true; // DO NOT set to true here to prevent auto-login on app start
      _saveUserToLocalStorage(); // Sync to local storage
    } else if (!_useFirebase) {
      // If not using Firebase, we rely on local storage loaded during _init
    } else {
      _isLoggedIn = false;
    }
    notifyListeners();
  }

  Future<void> _loadUserFromLocalStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _hasAccount = prefs.getBool('has_account') ?? false;
      final userData = prefs.getString('user_data');
      if (userData != null) {
        final userMap = json.decode(userData);
        _user = AppUser.fromJson(userMap);
        _role = _user?.role ?? 'User';
      }
    } catch (e) {
      // Handle error silently
    }
  }

  Future<void> _saveUserToLocalStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('has_account', true);
      if (_user != null) {
        await prefs.setString('user_data', json.encode(_user!.toJson()));
      }
    } catch (e) {
      // Handle error silently
    }
  }

  Future<void> signIn(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
      _isLoggedIn = true;
      
      if (_user != null) {
        // Run sync in background to speed up login
        DomainApiService.syncUser(_user!).catchError((e) {
          debugPrint('Background sync error during sign-in: $e');
        });
      }
      notifyListeners();
    } catch (e) {
      // Fallback to local storage if Firebase fails
      final prefs = await SharedPreferences.getInstance();
      final userData = prefs.getString('user_data');
      if (userData != null) {
        final userMap = json.decode(userData);
        final storedUser = AppUser.fromJson(userMap);
        if (storedUser.email == email) {
          _user = storedUser;
          _role = storedUser.role;
          _isLoggedIn = true;
          notifyListeners();
        } else {
          throw Exception('Invalid email or password');
        }
      } else {
        throw Exception('Invalid email or password');
      }
    }
  }

  Future<void> signUp(String email, String password, String role, String name, String phone, String profilePictureUrl) async {
    try {
      UserCredential userCredential = await _auth.createUserWithEmailAndPassword(email: email, password: password);
      await userCredential.user?.updateDisplayName(name);
      // Create AppUser and save to local storage
      _user = AppUser(
        uid: userCredential.user!.uid,
        email: email,
        name: name,
        phone: phone,
        role: role,
      );
      _role = role;
      _hasAccount = true;
      _isLoggedIn = false; // Ensure they have to log in manually after signup
      
      // Run sync in background to speed up signup
      DomainApiService.syncUser(_user!).catchError((e) {
        debugPrint('Background sync error during sign-up: $e');
      });

      await _saveUserToLocalStorage();
      notifyListeners();
    } catch (e) {
      // Fallback to local storage if Firebase fails
      _user = AppUser(
        uid: DateTime.now().millisecondsSinceEpoch.toString(),
        email: email,
        name: name,
        phone: phone,
        role: role,
      );
      _role = role;
      _hasAccount = true;
      _isLoggedIn = false;
      _saveUserToLocalStorage();
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
    _isLoggedIn = false;
    notifyListeners();
  }

  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } catch (e) {
      throw Exception('Failed to send password reset email');
    }
  }

  Future<void> updateUserProfile(Map<String, dynamic> updates) async {
    try {
      User? currentUser = _auth.currentUser;
      if (currentUser != null) {
        if (updates.containsKey('displayName')) {
          await currentUser.updateDisplayName(updates['displayName']);
        }
        if (updates.containsKey('email')) {
          await currentUser.updateEmail(updates['email']);
        }
        // Reload user to get updated data
        await currentUser.reload();
        _onAuthStateChanged(_auth.currentUser);
      }
    } catch (e) {
      throw Exception('Failed to update profile');
    }
  }
}
