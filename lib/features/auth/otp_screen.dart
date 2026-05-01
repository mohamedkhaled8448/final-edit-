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
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.purpose == OtpPurpose.register
            ? 'Activate your account'
            : 'Password reset'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 20),
              Icon(Icons.mark_email_read_outlined,
                  size: 72, color: scheme.primary),
              const SizedBox(height: 16),
              Text(
                'Enter the 4-digit code',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              if (_infoMessage != null)
                Text(
                  _infoMessage!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurface.withValues(alpha: 0.7)),
                ),
              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_codeLength, (i) => _OtpCell(
                      controller: _controllers[i],
                      focusNode: _focusNodes[i],
                      onChanged: (v) => _onDigitChanged(i, v),
                    )),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: (_verifying || _enteredCode.length != _codeLength)
                      ? null
                      : _verify,
                  child: _verifying
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Verify', style: TextStyle(fontSize: 16)),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    remaining > 0
                        ? 'Resend available in ${_formatCountdown(remaining)}'
                        : 'Didn\'t get the code?',
                    style: TextStyle(color: scheme.onSurface.withValues(alpha: 0.6)),
                  ),
                  const SizedBox(width: 6),
                  TextButton(
                    onPressed: (remaining > 0 || _resending) ? null : _resend,
                    child: _resending
                        ? const SizedBox(
                            height: 14,
                            width: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Resend'),
                  ),
                ],
              ),
            ],
          ),
        ),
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: SizedBox(
        width: 56,
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 1,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            counterText: '',
            border: OutlineInputBorder(),
          ),
          onChanged: onChanged,
        ),
      ),
    );
  }
}
