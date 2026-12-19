import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme.dart';
import 'legal_screen.dart';

/// Sign-in page for one role. The account must really be that role.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.role,
    this.schoolId,
    this.schoolName,
  });
  final String role;

  /// The school chosen on the landing page. When set, only people of that school can sign in here.
  final String? schoolId;
  final String? schoolName;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hide = true;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    _roll.dispose();
    _pin.dispose();
    super.dispose();
  }

  final _name = TextEditingController();
  final _roll = TextEditingController();
  final _pin = TextEditingController();

  bool get _byRoll => widget.role == Roles.student;

  /// Parents and teachers sign in with their mobile number as both username and password.
  bool get _byMobile => widget.role == Roles.parent || widget.role == Roles.teacher;

  Future<void> _signIn() async {
    if (_byRoll) {
      if (_name.text.trim().isEmpty ||
          _roll.text.trim().isEmpty ||
          _pin.text.trim().isEmpty) {
        setState(() => _error = 'Enter your full name, roll number and PIN.');
        return;
      }
    } else if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _error = _byMobile ? 'Enter your mobile number and password.' : 'Enter your email and password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      if (_byRoll) {
        await AuthService.signInStudent(_name.text, _roll.text, _pin.text);
      } else {
        await AuthService.signIn(AuthService.contactEmail(widget.role, _email.text), _password.text);
      }
      final user = AuthService.user!;
      final p = await AuthService.loadProfile(user);
      if (p == null) {
        await AuthService.signOut();
        throw 'This login is not set up yet. Please contact your school.';
      }
      if (widget.schoolId != null && p.schoolId != widget.schoolId) {
        await AuthService.signOut();
        throw 'This login does not belong to ${widget.schoolName ?? 'the school you chose'}. Go back and choose your own school.';
      }
      if (p.role != widget.role) {
        await AuthService.signOut();
        throw 'This login is a ${Roles.label(p.role)} login, not ${Roles.label(widget.role)}. Go back and choose ${Roles.label(p.role)}.';
      }
      // Parents and teachers confirm a one-time code sent to their mobile number.
      final phone = AuthService.otpPhone(user, p.role);
      if (phone != null) {
        final ok = await _confirmOtp(user, phone);
        if (!ok) {
          await AuthService.signOut();
          throw 'The one-time code was not confirmed. Please sign in again.';
        }
      }
      if (mounted) Navigator.of(context).pop();
    } on SchoolSuspended catch (e) {
      await AuthService.signOut();
      if (mounted) setState(() => _error = e.toString());
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is String ? e : AuthService.friendly(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Asks for the one-time code sent to [phone]. True once the code is right.
  Future<bool> _confirmOtp(User user, String phone) async {
    var sent = await AuthService.sendOtp(user, phone);
    if (!mounted) return false;
    final code = TextEditingController();
    String? error;
    bool busy = false;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Enter the OTP'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('A 6-digit code was sent to ${phone.replaceRange(3, 8, 'XXXXX')}.'),
              const SizedBox(height: 12),
              TextField(
                controller: code,
                autofocus: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(labelText: 'OTP', counterText: ''),
                onSubmitted: (_) => FocusScope.of(ctx).nextFocus(),
              ),
              if (error != null) Text(error!, style: const TextStyle(color: AppColors.danger)),
            ],
          ),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      setD(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        sent = await AuthService.sendOtp(user, phone);
                        setD(() => error = 'A new code was sent.');
                      } catch (e) {
                        setD(() => error = AuthService.friendly(e));
                      }
                      setD(() => busy = false);
                    },
              child: const Text('Resend'),
            ),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (code.text.trim().length != 6) {
                        setD(() => error = 'Enter the 6-digit code.');
                        return;
                      }
                      setD(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await sent.confirm(code.text.trim());
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setD(() {
                          busy = false;
                          error = AuthService.friendly(e);
                        });
                      }
                    },
              child: const Text('Verify'),
            ),
          ],
        ),
      ),
    );
    code.dispose();
    return ok ?? false;
  }

  Future<void> _forgot() async {
    if (_email.text.trim().isEmpty) {
      setState(() {
        _error = _byMobile ? 'Type your mobile number above first, then tap Forgot password.' : 'Type your email above first, then tap Forgot password.';
        _info = null;
      });
      return;
    }
    if (!_email.text.contains('@')) {
      setState(() {
        _error = 'Mobile logins have no reset email. Ask your school admin to reset your login.';
        _info = null;
      });
      return;
    }
    try {
      await AuthService.sendReset(_email.text);
      if (mounted) {
        setState(() {
          _error = null;
          _info = 'If that email has a login, a reset link has been sent. Check your inbox.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = Roles.label(widget.role);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.navy, AppColors.navy2, AppColors.teal],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Positioned(
                top: 8,
                left: 8,
                child: IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: Colors.white,
                  ),
                  tooltip: 'Back',
                ),
              ),
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Icon(
                              Icons.school,
                              size: 40,
                              color: AppColors.teal,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Sign in as $title',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: AppColors.navy,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.schoolName ?? 'School Platform',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 20),
                            if (_byRoll) ...[
                              TextField(
                                controller: _name,
                                decoration: const InputDecoration(
                                  labelText: 'Full name',
                                  prefixIcon: Icon(Icons.person_outline),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _roll,
                                decoration: const InputDecoration(
                                  labelText: 'Roll number',
                                  prefixIcon: Icon(Icons.numbers),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _pin,
                                obscureText: true,
                                keyboardType: TextInputType.number,
                                onSubmitted: (_) => _signIn(),
                                decoration: const InputDecoration(
                                  labelText: 'PIN',
                                  prefixIcon: Icon(Icons.lock_outline),
                                ),
                              ),
                            ] else ...[
                              TextField(
                                controller: _email,
                                keyboardType: _byMobile ? TextInputType.phone : TextInputType.emailAddress,
                                autofillHints: const [AutofillHints.username],
                                decoration: InputDecoration(
                                  labelText: _byMobile ? 'Mobile number' : 'Email',
                                  prefixIcon: Icon(_byMobile ? Icons.phone_outlined : Icons.mail_outline),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _password,
                                obscureText: _hide,
                                autofillHints: const [AutofillHints.password],
                                onSubmitted: (_) => _signIn(),
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    onPressed: () =>
                                        setState(() => _hide = !_hide),
                                    icon: Icon(
                                      _hide
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            if (_error != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(
                                  _error!,
                                  style: const TextStyle(
                                    color: AppColors.danger,
                                  ),
                                ),
                              ),
                            if (_info != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(
                                  _info!,
                                  style: const TextStyle(
                                    color: AppColors.navy2,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: _busy ? null : _signIn,
                              child: _busy
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text('Sign in'),
                            ),
                            if (!_byRoll)
                              TextButton(
                                onPressed: _busy ? null : _forgot,
                                child: const Text('Forgot password?'),
                              ),
                            const SizedBox(height: 8),
                            const Text(
                              'By signing in you agree to the terms of use and privacy policy.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const LegalLinks(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
