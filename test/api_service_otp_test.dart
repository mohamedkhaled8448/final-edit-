import 'dart:convert';

import 'package:city_library/core/api/api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(() {
    ApiService.resetHttpClientForTesting();
  });

  test('register returns OTP metadata without creating a session', () async {
    ApiService.setHttpClientForTesting(
      MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/User/register');
        expect(jsonDecode(request.body), {
          'Name': 'Test User',
          'Email': 'test@mti.edu.eg',
          'password': 'secret123',
        });
        return http.Response(
          jsonEncode({
            'email': 'test@mti.edu.eg',
            'expiresAt': '2026-05-04T18:00:00.000Z',
            'otpResent': true,
          }),
          201,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final result = await ApiService.register(
      'Test User',
      'test@mti.edu.eg',
      'secret123',
    );

    expect(result.email, 'test@mti.edu.eg');
    expect(result.otpResent, isTrue);
    expect(result.expiresAt, DateTime.parse('2026-05-04T18:00:00.000Z'));
  });

  test('verifyOtpRegister sends register purpose and saves returned token',
      () async {
    SharedPreferences.setMockInitialValues({});
    ApiService.setHttpClientForTesting(
      MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/User/verify-otp');
        expect(jsonDecode(request.body), {
          'email': 'test@mti.edu.eg',
          'code': '1234',
          'purpose': 'register',
        });
        return http.Response(
          jsonEncode({
            'token': 'session-token',
            'user': {
              'id': 'u1',
              'name': 'Test User',
              'email': 'test@mti.edu.eg',
              'memberSince': '2026-05-04T18:00:00.000Z',
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final user = await ApiService.verifyOtpRegister(
      email: 'test@mti.edu.eg',
      code: '1234',
    );
    final prefs = await SharedPreferences.getInstance();

    expect(user['email'], 'test@mti.edu.eg');
    expect(prefs.getString('auth_token'), 'session-token');
  });

  test('verifyOtpReset sends reset purpose and returns reset token', () async {
    ApiService.setHttpClientForTesting(
      MockClient((request) async {
        expect(jsonDecode(request.body), {
          'email': 'test@mti.edu.eg',
          'code': '5678',
          'purpose': 'reset-password',
        });
        return http.Response(
          jsonEncode({'resetToken': 'reset-token'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final token = await ApiService.verifyOtpReset(
      email: 'test@mti.edu.eg',
      code: '5678',
    );

    expect(token, 'reset-token');
  });

  test('invalid OTP response throws OtpVerifyException with attempts remaining',
      () async {
    ApiService.setHttpClientForTesting(
      MockClient((request) async {
        return http.Response(
          jsonEncode({
            'code': 'invalid',
            'message': 'Wrong code',
            'attemptsRemaining': 2,
          }),
          400,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    expect(
      () => ApiService.verifyOtpRegister(
        email: 'test@mti.edu.eg',
        code: '0000',
      ),
      throwsA(
        isA<OtpVerifyException>()
            .having((e) => e.code, 'code', 'invalid')
            .having((e) => e.attemptsRemaining, 'attemptsRemaining', 2),
      ),
    );
  });

  test('resendOtp maps rate limit response to remaining seconds', () async {
    ApiService.setHttpClientForTesting(
      MockClient((request) async {
        expect(jsonDecode(request.body), {
          'email': 'test@mti.edu.eg',
          'purpose': 'register',
        });
        return http.Response(
          jsonEncode({'code': 'rate_limited', 'remainingSeconds': 42}),
          429,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    expect(
      () => ApiService.resendOtp(
        email: 'test@mti.edu.eg',
        purpose: 'register',
      ),
      throwsA(
        isA<OtpRateLimitedException>()
            .having((e) => e.remainingSeconds, 'remainingSeconds', 42),
      ),
    );
  });
}
