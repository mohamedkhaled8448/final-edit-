import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_service.dart';
import '../../providers/user_provider.dart';
import '../home/main_screen.dart';
import 'reset_password_screen.dart';

enum OtpPurpose { register, resetPassword }

String _purposeParam(OtpPurpose p) =>
    p == OtpPurpose.register ? 'register' : 'reset-password';

/// 4-digit OTP entry screen. Drives both registration activation and
/// password-reset flows.
class OtpScreen extends StatefulWidget {
  final String email;
  final OtpPurpose purpose;
  final DateTime? expiresAt; // drives the countdown timer
  final bool otpAlreadySent; // true if the BE issued a fresh code before we got here

  const OtpScreen({
    super.key,
    required this.email,
    required this.purpose,
    this.expiresAt,
    this.otpAlreadySent = true,
  });

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  static const int _codeLength = 4;

  final List<TextEditingController> _controllers =
      List.generate(_codeLength, (_) => TextEditingController());
  final List<FocusNode> _focusNodes =
      List.generate(_codeLength, (_) => FocusNode());

  Timer? _ticker;
  DateTime? _expiresAt;
  bool _verifying = false;
  bool _resending = false;
  String? _infoMessage;

  @override
  void initState() {
    super.initState();
    _expiresAt = widget.expiresAt;
    _infoMessage = widget.otpAlreadySent
        ? 'We sent a 4-digit code to ${widget.email}.'
        : 'A previous code is still valid — check your inbox.';
    _startTicker();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    for (final c in _controllers) {
      c.dispose();
    }
    for (final n in _focusNodes) {
      n.dispose();
    }
    super.dispose();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
    });
  }

  int get _remainingSeconds {
    final e = _expiresAt;
    if (e == null) return 0;
    final diff = e.difference(DateTime.now()).inSeconds;
    return diff > 0 ? diff : 0;
  }

  String get _enteredCode =>
      _controllers.map((c) => c.text).join();

  void _onDigitChanged(int index, String value) {
    if (value.isNotEmpty && index + 1 < _codeLength) {
      _focusNodes[index + 1].requestFocus();
    }
    if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
    if (_enteredCode.length == _codeLength) {
      _verify();
    }
    setState(() {});
  }

  Future<void> _verify() async {
    if (_verifying) return;
    final code = _enteredCode;
    if (code.length != _codeLength) return;
    setState(() {
      _verifying = true;
      _infoMessage = null;
    });
    try {
      if (widget.purpose == OtpPurpose.register) {
        final userProvider =
            Provider.of<UserProvider>(context, listen: false);
        final ok = await userProvider.completeRegistration(widget.email, code);
        if (!mounted) return;
        if (ok) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => MainScreen()),
            (_) => false,
          );
        } else {
          _showError(userProvider.error ?? 'Verification failed');
          _clearCode();
        }
      } else {
        final resetToken = await ApiService.verifyOtpReset(
          email: widget.email,
          code: code,
        );
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => ResetPasswordScreen(
              email: widget.email,
              resetToken: resetToken,
            ),
          ),
        );
      }
    } on OtpVerifyException catch (e) {
      _clearCode();
      final msg = e.attemptsRemaining != null
          ? '${e.message} (${e.attemptsRemaining} attempts left)'
          : e.message;
      _showError(msg);
    } catch (e) {
      _clearCode();
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    if (_resending || _remainingSeconds > 0) return;
    setState(() {
      _resending = true;
      _infoMessage = null;
    });
    try {
      final newExpiry = await ApiService.resendOtp(
        email: widget.email,
        purpose: _purposeParam(widget.purpose),
      );
      if (!mounted) return;
      setState(() {
        _expiresAt = newExpiry;
        _infoMessage = 'A new code was sent.';
      });
    } on OtpRateLimitedException catch (e) {
      if (!mounted) return;
      setState(() {
        _expiresAt = DateTime.now().add(Duration(seconds: e.remainingSeconds));
        _infoMessage =
            'A valid code is still active. Try again after the timer.';
      });
    } catch (e) {
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  void _clearCode() {
    for (final c in _controllers) {
      c.clear();
    }
    _focusNodes[0].requestFocus();
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Theme.of(context).colorScheme.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _formatCountdown(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final remaining = _remainingSeconds;
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.purpose == OtpPurpose.register
            ? 'Activate your account'
            : 'Password reset'),
      ),
      body: Stack(
        children: [
          // Background blobs
          Positioned(
            top: -100,
            right: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colorScheme.primary.withOpacity(0.06),
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 20),
                  Center(
                    child: Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withOpacity(0.08),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.mark_email_read_outlined,
                        size: 44,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'Enter Verification Code',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: colorScheme.onSurface,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_infoMessage != null)
                    Text(
                      _infoMessage!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: colorScheme.onSurface.withOpacity(0.6),
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                  const SizedBox(height: 36),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_codeLength, (i) => _OtpCell(
                          controller: _controllers[i],
                          focusNode: _focusNodes[i],
                          onChanged: (v) => _onDigitChanged(i, v),
                        )),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      onPressed: (_verifying || _enteredCode.length != _codeLength)
                          ? null
                          : _verify,
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _verifying
                          ? SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: isDark ? const Color(0xFF0F172A) : Colors.white,
                              ),
                            )
                          : const Text('Verify Code', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        remaining > 0
                            ? 'Resend code in ${_formatCountdown(remaining)}'
                            : 'Didn\'t get the code?',
                        style: TextStyle(
                          color: colorScheme.onSurface.withOpacity(0.55),
                          fontWeight: FontWeight.w500,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(width: 4),
                      if (remaining == 0)
                        TextButton(
                          onPressed: _resending ? null : _resend,
                          child: _resending
                              ? const SizedBox(
                                  height: 14,
                                  width: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Text(
                                  'Resend',
                                  style: TextStyle(
                                    color: colorScheme.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OtpCell extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  const _OtpCell({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: SizedBox(
        width: 60,
        height: 60,
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 1,
          style: TextStyle(
            fontSize: 22, 
            fontWeight: FontWeight.bold,
            color: colorScheme.onSurface,
          ),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            counterText: '',
            filled: true,
            fillColor: isDark ? const Color(0xFF1E2640) : const Color(0xFFF1F5F9),
            contentPadding: EdgeInsets.zero,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: colorScheme.primary, width: 2),
            ),
          ),
          onChanged: onChanged,
        ),
      ),
    );
  }
}
