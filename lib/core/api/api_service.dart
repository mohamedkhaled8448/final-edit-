import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/book.dart';
import '../../main.dart'; // To access navigatorKey
import '../../providers/user_provider.dart';
import '../../features/auth/login_screen.dart'; // Adjust import for navigation

/// Custom exception for API errors with a user-friendly message.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, {this.statusCode});

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

/// Thrown on login when the student account exists but isActive=false.
/// Callers should route to the OTP screen for purpose='register'.
class AccountNotActivatedException implements Exception {
  final String email;
  final bool otpResent;
  final int? remainingSeconds;
  AccountNotActivatedException({
    required this.email,
    required this.otpResent,
    this.remainingSeconds,
  });
  @override
  String toString() => 'Account not activated';
}

/// Thrown on resend/forgot when a valid OTP already exists.
class OtpRateLimitedException implements Exception {
  final int remainingSeconds;
  OtpRateLimitedException(this.remainingSeconds);
  @override
  String toString() =>
      'A valid code was already sent. Try again in $remainingSeconds s.';
}

/// Thrown on verify when the code is wrong, expired, or exhausted.
class OtpVerifyException implements Exception {
  final String code; // 'invalid' | 'expired' | 'exhausted'
  final String message;
  final int? attemptsRemaining;
  OtpVerifyException({
    required this.code,
    required this.message,
    this.attemptsRemaining,
  });
  @override
  String toString() => message;
}

/// Outcome of POST /User/register — no session token yet.
class RegisterResult {
  final String email;
  final DateTime? expiresAt;
  final bool otpResent;
  RegisterResult({
    required this.email,
    required this.expiresAt,
    required this.otpResent,
  });
}

class ApiService {
  static const String baseUrl =
      'https://graduation-project-one-xi.vercel.app/api';
  static http.Client _httpClient = http.Client();

  static void setHttpClientForTesting(http.Client client) {
    _httpClient = client;
  }

  static void resetHttpClientForTesting() {
    _httpClient.close();
    _httpClient = http.Client();
  }

  /// Host origin (baseUrl without the /api suffix) — used to resolve relative
  /// image paths like "/static/rooms/foo.jpg" returned by the backend.
  static String get hostUrl => baseUrl.endsWith('/api')
      ? baseUrl.substring(0, baseUrl.length - 4)
      : baseUrl;

  static const Duration timeout = Duration(seconds: 15);

  static const Map<String, String> headers = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  /// Handles 401 globally by logging out and navigating to LoginScreen
  static void _handleUnauthorized() {
    final context = navigatorKey.currentContext;
    if (context != null) {
      Provider.of<UserProvider>(context, listen: false).logout();
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Session expired. Please log in again.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

// ================= AUTH HEADERS =================
  static Future<Map<String, String>> authHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');

    print("🔑 TOKEN USED: $token");

    if (token != null && token.isNotEmpty) {
      return {
        ...headers,
        "Authorization": "Bearer $token",
      };
    }

    return headers;
  }

  /// Helper: make a GET request with auth and standard error handling.
  static Future<dynamic> _authGet(String path) async {
    final url = Uri.parse('$baseUrl$path');
    final response = await _httpClient
        .get(url, headers: await authHeaders())
        .timeout(timeout);

    if (response.statusCode == 200 || response.statusCode == 201) {
      return jsonDecode(response.body);
    } else {
      if (response.statusCode == 401) _handleUnauthorized();
      final data = jsonDecode(response.body);
      throw ApiException(
        data['message']?.toString() ??
            'Request failed (${response.statusCode})',
        statusCode: response.statusCode,
      );
    }
  }

  /// Helper: make a POST request with auth and standard error handling.
  static Future<dynamic> _authPost(
      String path, Map<String, dynamic> body) async {
    final url = Uri.parse('$baseUrl$path');
    print("📤 POST $url");
    print("📤 BODY: ${jsonEncode(body)}");

    final response = await _httpClient
        .post(url, headers: await authHeaders(), body: jsonEncode(body))
        .timeout(timeout);

    print("📥 POST RESPONSE STATUS: ${response.statusCode}");
    print("📥 POST RESPONSE BODY: ${response.body}");

    if (response.statusCode == 200 || response.statusCode == 201) {
      return jsonDecode(response.body);
    } else {
      if (response.statusCode == 401) _handleUnauthorized();
      Map<String, dynamic> data = {};
      try {
        data = jsonDecode(response.body);
      } catch (_) {}
      final errorMsg = data['message']?.toString() ??
          data['error']?.toString() ??
          'Request failed (${response.statusCode})';
      throw ApiException(errorMsg, statusCode: response.statusCode);
    }
  }

  /// Helper: make a DELETE request with auth and standard error handling.
  static Future<dynamic> _authDelete(String path) async {
    final url = Uri.parse('$baseUrl$path');
    final response = await _httpClient
        .delete(url, headers: await authHeaders())
        .timeout(timeout);

    if (response.statusCode == 200 || response.statusCode == 201) {
      if (response.body.isNotEmpty) {
        return jsonDecode(response.body);
      }
      return {};
    } else {
      if (response.statusCode == 401) _handleUnauthorized();
      final data = response.body.isNotEmpty ? jsonDecode(response.body) : {};
      throw ApiException(
        data['message']?.toString() ?? 'Delete failed (${response.statusCode})',
        statusCode: response.statusCode,
      );
    }
  }

  /// Helper: make a PUT request with auth and standard error handling.
  static Future<dynamic> _authPut(
      String path, Map<String, dynamic> body) async {
    final url = Uri.parse('$baseUrl$path');
    final response = await _httpClient
        .put(url, headers: await authHeaders(), body: jsonEncode(body))
        .timeout(timeout);

    if (response.statusCode == 200 || response.statusCode == 201) {
      return jsonDecode(response.body);
    } else {
      if (response.statusCode == 401) _handleUnauthorized();
      final data = jsonDecode(response.body);
      throw ApiException(
        data['message']?.toString() ?? 'Update failed (${response.statusCode})',
        statusCode: response.statusCode,
      );
    }
  }

// ================= LOGIN =================
  static Future<Map<String, dynamic>> login(
      String email, String password) async {
    final url = Uri.parse('$baseUrl/User/login');

    final response = await _httpClient
        .post(
          url,
          headers: headers,
          body: jsonEncode({"email": email, "password": password}),
        )
        .timeout(timeout);

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      final token = data['token'];
      final user = data['user'];
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', token);
      return {"token": token, "user": user};
    }

    if (response.statusCode == 403 && data['code'] == 'needs_activation') {
      throw AccountNotActivatedException(
        email: (data['email'] ?? email).toString(),
        otpResent: data['otpResent'] == true,
        remainingSeconds: (data['remainingSeconds'] as num?)?.toInt(),
      );
    }

    throw Exception(data['message'] ?? 'Login failed');
  }

// ================= REGISTER =================
  static Future<RegisterResult> register(
      String name, String email, String password) async {
    print('📤 [REGISTER] Triggering registration API...');
    print('📤 [REGISTER] Name: $name, Email: $email');
    final url = Uri.parse('$baseUrl/User/register');

    final response = await _httpClient
        .post(
          url,
          headers: headers,
          body: jsonEncode({
            "Name": name,
            "Email": email,
            "password": password,
          }),
        )
        .timeout(timeout);

    final data = jsonDecode(response.body);

    print('📥 [REGISTER] Status: ${response.statusCode}');
    print('📥 [REGISTER] Response: $data');

    if (response.statusCode == 200 || response.statusCode == 201) {
      print('✅ [REGISTER] Success — needsActivation: ${data['needsActivation']}, otpResent: ${data['otpResent']}');
      return RegisterResult(
        email: (data['email'] ?? email).toString(),
        expiresAt: data['expiresAt'] != null
            ? DateTime.tryParse(data['expiresAt'].toString())
            : null,
        otpResent: data['otpResent'] == true,
      );
    }

    print('❌ [REGISTER] Failed: ${data['message']}');
    throw Exception(data['message'] ?? 'Registration failed');
  }

// ================= OTP =================
  /// Verify a registration OTP. Activates the account and saves the returned
  /// session token. Returns the `user` map from the server.
  static Future<Map<String, dynamic>> verifyOtpRegister({
    required String email,
    required String code,
  }) async {
    print('📤 [VERIFY-OTP-REGISTER] email: $email, code: $code');
    final data =
        await _postOtpVerify(email: email, code: code, purpose: 'register');
    print('📥 [VERIFY-OTP-REGISTER] Response: $data');
    final token = data['token'];
    if (token is String && token.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', token);
      print('✅ [VERIFY-OTP-REGISTER] Token saved, account activated');
    }
    return Map<String, dynamic>.from(data['user'] as Map);
  }

  /// Verify a password-reset OTP. Returns the short-lived reset token that
  /// the caller must pass to [resetPassword].
  static Future<String> verifyOtpReset({
    required String email,
    required String code,
  }) async {
    final data = await _postOtpVerify(
      email: email,
      code: code,
      purpose: 'reset-password',
    );
    return data['resetToken'] as String;
  }

  static Future<Map<String, dynamic>> _postOtpVerify({
    required String email,
    required String code,
    required String purpose,
  }) async {
    final url = Uri.parse('$baseUrl/User/verify-otp');
    final response = await _httpClient
        .post(
          url,
          headers: headers,
          body: jsonEncode({
            'email': email,
            'code': code,
            'purpose': purpose,
          }),
        )
        .timeout(timeout);
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) return Map<String, dynamic>.from(data);
    if (response.statusCode == 400 && data['code'] == 'invalid') {
      throw OtpVerifyException(
        code: 'invalid',
        message: data['message']?.toString() ?? 'Wrong code',
        attemptsRemaining: (data['attemptsRemaining'] as num?)?.toInt(),
      );
    }
    if (response.statusCode == 410) {
      throw OtpVerifyException(code: 'expired', message: 'Code expired');
    }
    if (response.statusCode == 429) {
      throw OtpVerifyException(code: 'exhausted', message: 'Too many attempts');
    }
    throw Exception(data['message'] ?? 'Verification failed');
  }

  /// Resend an OTP. Throws [OtpRateLimitedException] if a valid code still
  /// exists for (email, purpose).
  static Future<DateTime?> resendOtp({
    required String email,
    required String purpose,
  }) async {
    print('📤 [RESEND-OTP] email: $email, purpose: $purpose');
    final url = Uri.parse('$baseUrl/User/resend-otp');
    final response = await _httpClient
        .post(
          url,
          headers: headers,
          body: jsonEncode({'email': email, 'purpose': purpose}),
        )
        .timeout(timeout);
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      print('✅ [RESEND-OTP] New code sent successfully');
      return data['expiresAt'] != null
          ? DateTime.tryParse(data['expiresAt'].toString())
          : null;
    }
    if (response.statusCode == 429 && data['code'] == 'rate_limited') {
      throw OtpRateLimitedException(
        (data['remainingSeconds'] as num?)?.toInt() ?? 0,
      );
    }
    throw Exception(data['message'] ?? 'Could not resend code');
  }

  /// Kick off a password-reset flow. Always returns 200 from the server
  /// (neutral response to avoid user enumeration).
  static Future<void> forgotPassword(String email) async {
    final url = Uri.parse('$baseUrl/User/forgot-password');
    final response = await _httpClient
        .post(url, headers: headers, body: jsonEncode({'email': email}))
        .timeout(timeout);
    if (response.statusCode == 200) return;
    if (response.statusCode == 429) {
      final data = jsonDecode(response.body);
      throw OtpRateLimitedException(
        (data['remainingSeconds'] as num?)?.toInt() ?? 0,
      );
    }
    final data = jsonDecode(response.body);
    throw Exception(data['message'] ?? 'Could not start reset');
  }

  /// Finish a password-reset flow. [resetToken] comes from [verifyOtpReset].
  static Future<void> resetPassword({
    required String resetToken,
    required String newPassword,
  }) async {
    final url = Uri.parse('$baseUrl/User/reset-password');
    final response = await _httpClient
        .post(
          url,
          headers: headers,
          body: jsonEncode({
            'resetToken': resetToken,
            'newPassword': newPassword,
          }),
        )
        .timeout(timeout);
    if (response.statusCode == 200) return;
    final data = jsonDecode(response.body);
    throw Exception(data['message'] ?? 'Password reset failed');
  }

// ================= GET CURRENT USER =================
  static Future<Map<String, dynamic>> getMe() async {
    print("👤 GET ME START");
    final data = await _authGet('/User/me');
    print("📥 ME RESPONSE: $data");
    if (data is Map<String, dynamic>) return data;
    return {};
  }

// ================= GET BOOKS =================
  static Future<List<Book>> getBooks() async {
    final url = Uri.parse('$baseUrl/Books');

    print("📚 GET BOOKS START");

    final response = await _httpClient
        .get(url, headers: await authHeaders())
        .timeout(timeout);

    print("📥 STATUS: ${response.statusCode}");
    print("📥 BODY: ${response.body}");

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);

      List list;

      if (decoded is List) {
        list = decoded;
      } else {
        list = decoded['books'] ?? [];
      }

      return list.map((e) => Book.fromJson(e)).toList();
    } else {
      throw ApiException("Failed to load books (${response.statusCode})");
    }
  }

// ================= CHECKOUT BOOK =================
  static Future<Map<String, dynamic>> checkoutBook(String userId, String bookId,
      {DateTime? borrowDate, DateTime? dueDate}) async {
    print("📤 CHECKOUT: userId=$userId bookId=$bookId");

    final body = <String, dynamic>{};
    if (borrowDate != null) body['borrowDate'] = borrowDate.toIso8601String();
    if (dueDate != null) body['dueDate'] = dueDate.toIso8601String();

    final data = await _authPost('/Books/$bookId/checkout', body);
    print("📥 CHECKOUT RESPONSE: $data");
    if (data is Map<String, dynamic>) return data;
    return {};
  }

// ================= RETURN BOOK =================
  static Future<void> returnBook(String userId, String bookId) async {
    print("📤 RETURN: bookId=$bookId");
    await _authPost('/Books/$bookId/return', {});
  }

// ================= GET MY BORROWS =================
  static Future<List<Map<String, dynamic>>> getMyBorrows() async {
    print("📚 GET MY BORROWS");
    final data = await _authGet('/Books/my-borrows');
    if (data is Map && data['data'] is List) {
      return (data['data'] as List).cast<Map<String, dynamic>>();
    }
    if (data is List) return data.cast<Map<String, dynamic>>();
    return [];
  }

// ================= COMMENTS (REVIEWS) =================

  /// Fetch all comments for a specific book.
  static Future<List<Map<String, dynamic>>> getComments(String bookId) async {
    print("💬 GET COMMENTS for bookId=$bookId");
    try {
      final data = await _authGet('/comments/$bookId');
      if (data is List) {
        return data.cast<Map<String, dynamic>>();
      } else if (data is Map && data['comments'] != null) {
        return (data['comments'] as List).cast<Map<String, dynamic>>();
      }
      return [];
    } on ApiException catch (e) {
      // 404 likely means no comments yet — return empty list
      if (e.statusCode == 404) return [];
      rethrow;
    }
  }

  /// Add a comment for a book.
  /// New endpoint: POST /books/{bookId}/comment — bookId is in the URL, not body.
  static Future<Map<String, dynamic>> addComment({
    required String bookId,
    required String comment,
    int rating = 0,
  }) async {
    if (bookId.isEmpty ||
        bookId == '1' ||
        bookId == 'null' ||
        bookId.trim().isEmpty) {
      throw ApiException("bookId is required and cannot be empty or fake.");
    }

    // Body: only the comment text — no bookId
    final body = <String, dynamic>{
      'text': comment,
    };

    print("📤 ADD COMMENT:");
    print("   URL    : /books/$bookId/comment");
    print("   body   : ${jsonEncode(body)}");

    final data = await _authPost('/books/$bookId/comment', body);

    print("📥 ADD COMMENT RESPONSE: $data");
    if (data is Map<String, dynamic>) return data;
    return {};
  }

  /// Delete a comment by its ID.
  static Future<void> deleteComment(String commentId) async {
    print("💬 DELETE COMMENT id=$commentId");
    await _authDelete('/comments/$commentId');
  }

  /// Edit/update a comment.
  static Future<Map<String, dynamic>> editComment({
    required String commentId,
    required String comment,
  }) async {
    print("💬 EDIT COMMENT id=$commentId");
    final data = await _authPut('/comments/$commentId', {
      'text': comment,
    });
    if (data is Map<String, dynamic>) return data;
    return {};
  }

// ================= RATINGS =================

  /// Fetch ratings for a specific book and compute average/count.
  static Future<Map<String, dynamic>> getRatings(String bookId) async {
    print("⭐ GET RATINGS for bookId=$bookId");
    try {
      final data = await _authGet('/ratings/$bookId');
      print("📥 RAW RATINGS RESPONSE: $data");

      // Backend returns { success: true, data: [{star: 5, user: {...}, ...}, ...] }
      if (data is Map<String, dynamic> && data['data'] is List) {
        final ratings = data['data'] as List;
        if (ratings.isEmpty)
          return {'average': 0.0, 'count': 0, '_rawRatings': []};

        double total = 0;
        for (final r in ratings) {
          total += (r['star'] as num?)?.toDouble() ?? 0;
        }
        final avg = total / ratings.length;
        return {
          'average': avg,
          'count': ratings.length,
          '_rawRatings': ratings
        };
      }

      if (data is Map<String, dynamic>) return data;
      return {};
    } on ApiException catch (e) {
      if (e.statusCode == 404) return {};
      rethrow;
    }
  }

  /// Submit a rating for a book via the ratings endpoint.
  /// POST /ratings/ with { bookId, star } — uses the Rating model for per-user tracking.
  static Future<Map<String, dynamic>> addRating({
    required String bookId,
    required int rating,
  }) async {
    if (bookId.isEmpty ||
        bookId == '1' ||
        bookId == 'null' ||
        bookId.trim().isEmpty) {
      throw ApiException("bookId is required and cannot be empty or fake.");
    }

    final body = <String, dynamic>{
      'bookId': bookId,
      'star': rating,
    };

    print("📤 ADD RATING:");
    print("   URL    : /ratings/");
    print("   body   : ${jsonEncode(body)}");

    final data = await _authPost('/ratings/', body);

    print("📥 ADD RATING RESPONSE: $data");
    if (data is Map<String, dynamic>) return data;
    return {};
  }

// ================= ROOMS =================

  /// Fetch all available rooms from the API.
  static Future<List<Map<String, dynamic>>> getRooms() async {
    print("🏠 GET ROOMS START");
    try {
      final data = await _authGet('/bookings/rooms');
      print("📥 ROOMS RESPONSE: $data");

      List<dynamic> list = [];
      if (data is List) {
        list = data;
      } else if (data is Map) {
        if (data['data'] != null && data['data'] is List) {
          list = data['data'];
        } else if (data['rooms'] != null && data['rooms'] is List) {
          list = data['rooms'];
        }
      }

      print("📥 PARSED ROOMS COUNT: ${list.length}");
      return list.cast<Map<String, dynamic>>();
    } on ApiException catch (e) {
      if (e.statusCode == 404) return [];
      rethrow;
    }
  }

// ================= ROOM BOOKINGS =================

  /// Book a room.
  static Future<Map<String, dynamic>> bookRoom({
    required String roomId,
    required String startTime,
    required String endTime,
  }) async {
    final url = Uri.parse('$baseUrl/bookings/book');

    // --- Validation ---
    if (roomId.isEmpty) {
      throw ApiException('roomId cannot be empty');
    }

    // Parse the LOCAL ISO string — no timezone conversion needed since the
    // provider now passes a local DateTime ISO string (no .toUtc() shift).
    final startDT = DateTime.parse(startTime);
    final endDT = DateTime.parse(endTime);

    // Build date as YYYY-MM-DD from local DateTime
    final bookingDate = '${startDT.year}-'
        '${startDT.month.toString().padLeft(2, '0')}-'
        '${startDT.day.toString().padLeft(2, '0')}';

    // Build 24-hour HH:mm strings directly from DateTime.hour (always 0–23)
    final formattedStart = '${startDT.hour.toString().padLeft(2, '0')}:'
        '${startDT.minute.toString().padLeft(2, '0')}';
    final formattedEnd = '${endDT.hour.toString().padLeft(2, '0')}:'
        '${endDT.minute.toString().padLeft(2, '0')}';

    // Validate derived values before sending
    if (bookingDate.isEmpty) throw ApiException('bookingDate is invalid');
    if (formattedStart.compareTo(formattedEnd) >= 0) {
      throw ApiException('startTime must be before endTime');
    }

    final requestBody = {
      'room': roomId, // API expects 'room', not 'roomId'
      'bookingDate': bookingDate, // API expects 'bookingDate', not 'date'
      'startTime': formattedStart, // e.g. "19:45"
      'endTime': formattedEnd, // e.g. "21:00"
    };

    // Debug log — printed BEFORE the request so we can verify format
    print('📤 BOOK ROOM REQUEST:');
    print('   room       : $roomId');
    print('   bookingDate: $bookingDate');
    print('   startTime  : $formattedStart  (24-h HH:mm)');
    print('   endTime    : $formattedEnd    (24-h HH:mm)');
    print('   full body  : ${jsonEncode(requestBody)}');

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token') ?? '';

    final response = await _httpClient
        .post(
          url,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode(requestBody),
        )
        .timeout(timeout);

    print('📥 BOOK ROOM STATUS: ${response.statusCode}');
    print('📥 BOOK ROOM BODY  : ${response.body}');

    if (response.statusCode == 200 || response.statusCode == 201) {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {};
    } else {
      if (response.statusCode == 401) _handleUnauthorized();
      Map<String, dynamic> data = {};
      try {
        data = jsonDecode(response.body);
      } catch (_) {}
      throw ApiException(
        data['message'] ?? 'Failed to reserve room',
        statusCode: response.statusCode,
      );
    }
  }

  /// Fetch my bookings/reservations.
  static Future<List<Map<String, dynamic>>> getMyBookings() async {
    print("🏠 GET MY BOOKINGS");
    try {
      final data = await _authGet('/bookings/my-bookings');
      print("📥 MY BOOKINGS RESPONSE: $data");

      List<dynamic> list = [];
      if (data is List) {
        list = data;
      } else if (data is Map) {
        if (data['data'] != null && data['data'] is List) {
          list = data['data'];
        } else if (data['bookings'] != null && data['bookings'] is List) {
          list = data['bookings'];
        }
      }

      print("📥 PARSED BOOKINGS COUNT: ${list.length}");
      return list.cast<Map<String, dynamic>>();
    } on ApiException catch (e) {
      if (e.statusCode == 404) return [];
      rethrow;
    }
  }

  /// Cancel a booking.
  static Future<void> cancelBooking(String bookingId) async {
    print("🏠 CANCEL BOOKING id=$bookingId");
    await _authDelete('/bookings/$bookingId');
  }

  // ================= NOTIFICATIONS =================

  static Future<List<Map<String, dynamic>>> getNotifications() async {
    print("🔔 GET NOTIFICATIONS");
    final data = await _authGet('/notifications');
    if (data is Map && data['data'] is List) {
      return (data['data'] as List).cast<Map<String, dynamic>>();
    }
    if (data is List) return data.cast<Map<String, dynamic>>();
    return [];
  }

  static Future<void> markNotificationsRead() async {
    await _authPut('/notifications/read', {});
  }

  // ================= CHATBOT =================

  static Future<String> chat(String message) async {
    print("🤖 CHAT: $message");
    final data = await _authPost('/chat', {'message': message});
    return data['response']?.toString() ?? 'No response';
  }

  // ================= FAVORITES =================

  /// Add a book to favorites.
  static Future<Map<String, dynamic>> addFavorite({
    required String bookId,
  }) async {
    print("❤️ ADD TO FAVORITE bookId=$bookId");

    if (bookId.isEmpty ||
        bookId == '1' ||
        bookId == 'null' ||
        bookId.trim().isEmpty) {
      throw ApiException("bookId is required and cannot be empty or fake.");
    }

    final body = {
      'bookId': bookId,
    };

    print("📤 REQUEST BODY: ${jsonEncode(body)}");

    final data = await _authPost('/User/favorite', body);

    print("📥 RESPONSE: $data");

    if (data is Map<String, dynamic>) return data;
    return {};
  }
}
