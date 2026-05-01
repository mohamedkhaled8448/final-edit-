import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user.dart';
import '../core/api/api_service.dart';

class UserProvider extends ChangeNotifier {
  User? _user;
  bool isLoading = false;
  String? error;

  User? get currentUser => _user;

// ================= AUTO LOGIN =================
  Future<bool> tryAutoLogin() async {
    final prefs = await SharedPreferences.getInstance();
    final userJson = prefs.getString('user');
    final token = prefs.getString('auth_token');

    // Step 1: No saved session → skip auto-login
    if (userJson == null || token == null || token.isEmpty) {
      print("🔑 AUTO LOGIN: No saved session found.");
      return false;
    }

    // Step 2: Load saved user from local storage
    try {
      _user = User.fromJson(jsonDecode(userJson));
      notifyListeners();
    } catch (e) {
      print("❌ AUTO LOGIN: Failed to parse saved user — $e");
      await logout();
      return false;
    }

    // Step 3: Validate session with backend
    try {
      print("🔍 AUTO LOGIN: Validating session with backend...");
      await ApiService.getBooks();
      print("✅ AUTO LOGIN: Session valid. Proceeding to main screen.");
      return true;
    } catch (e) {
      print("❌ AUTO LOGIN: Session invalid or account deleted — $e");
      await logout();
      return false;
    }
  }

// ================= LOGIN =================
  /// Returns true on success. Throws [AccountNotActivatedException] when the
  /// student needs to verify their email; callers should route to the OTP
  /// screen in that case.
  Future<bool> login(String email, String password) async {
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      final result = await ApiService.login(email, password);
      _user = User.fromJson(result['user']);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user', jsonEncode(_user!.toJson()));
      return true;
    } on AccountNotActivatedException {
      rethrow; // UI handles routing to OTP screen
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

// ================= REGISTER =================
  /// Registers a new student account and triggers an activation OTP. The
  /// returned [RegisterResult] tells the caller which email to send to the
  /// OTP screen and whether a fresh code was issued. Returns null on error.
  Future<RegisterResult?> register(
      String name, String email, String password) async {
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      return await ApiService.register(name, email, password);
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
      return null;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

// ================= COMPLETE OTP REGISTRATION =================
  /// Final step of signup: verify the OTP and log the user in.
  Future<bool> completeRegistration(String email, String code) async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      final userJson = await ApiService.verifyOtpRegister(email: email, code: code);
      _user = User.fromJson(userJson);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user', jsonEncode(_user!.toJson()));
      return true;
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

// ================= LOGOUT =================
  Future<void> logout() async {
    _user = null;
    error = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user');
    await prefs.remove('auth_token');
    notifyListeners();
  }
}
