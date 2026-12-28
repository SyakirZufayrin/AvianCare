import 'package:flutter/material.dart';

import '../state/auth_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/coop_banner.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.auth});
  final AuthController auth;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _open(Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              children: [
                const SizedBox(
                  width: double.infinity,
                  child: CoopBanner(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(height: 24),
                        FittedBox(
                          child: Text(
                            'AvianCare',
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1,
                            ),
                          ),
                        ),
                        SizedBox(height: 6),
                        Text('Smart coop monitoring'),
                        SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Welcome back',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const Text('Sign in to monitor your coop'),
                        const SizedBox(height: 18),
                        AsyncForm(
                          submitLabel: 'Log In',
                          onSubmit: () =>
                              widget.auth.signIn(_email.text, _password.text),
                          fields: (submit) => [
                            TextFormField(
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              validator: validateEmail,
                              decoration: const InputDecoration(
                                labelText: 'Email Address',
                                prefixIcon: Icon(Icons.mail_outline_rounded),
                              ),
                            ),
                            PasswordField(
                              controller: _password,
                              label: 'Password',
                              validator: (v) => (v ?? '').isEmpty
                                  ? 'Enter your password'
                                  : null,
                              onSubmitted: submit,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Center(
                          child: TextButton(
                            onPressed: () => _open(
                              ResetPasswordScreen(
                                auth: widget.auth,
                                email: _email.text,
                              ),
                            ),
                            child: const Text('Forgot Password?'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('New user?'),
                    TextButton(
                      onPressed: () => _open(RegisterScreen(auth: widget.auth)),
                      child: const Text('Create Account'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.auth});
  final AuthController auth;
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
    title: 'Create Account',
    children: [
      AsyncForm(
        submitLabel: 'Create Account',
        onSubmit: () async {
          final navigator = Navigator.of(context);
          await widget.auth.register(
            fullName: _name.text,
            email: _email.text,
            phone: _phone.text,
            password: _password.text,
          );
          navigator.popUntil((r) => r.isFirst);
        },
        fields: (submit) => [
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            validator: validateRequired('your name'),
            decoration: const InputDecoration(
              labelText: 'Full Name',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
          ),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            validator: validateEmail,
            decoration: const InputDecoration(
              labelText: 'Email Address',
              prefixIcon: Icon(Icons.mail_outline_rounded),
            ),
          ),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            validator: validatePhone,
            decoration: InputDecoration(
              labelText: 'Phone Number',
              helperText: widget.auth.service.resetsByEmail
                  ? null
                  : 'Used to reset your password if you forget it',
              prefixIcon: const Icon(Icons.phone_outlined),
            ),
          ),
          PasswordField(controller: _password, label: 'Password'),
          PasswordField(
            controller: _confirm,
            label: 'Confirm Password',
            validator: (v) =>
                v == _password.text ? null : 'Passwords do not match',
            onSubmitted: submit,
          ),
        ],
      ),
    ],
  );
}

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, required this.auth, this.email = ''});
  final AuthController auth;
  final String email;
  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  late final _email = TextEditingController(text: widget.email);
  final _phone = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = widget.auth.service;
    final byEmail = service.resetsByEmail;
    return FormPage(
      title: 'Reset Password',
      children: [
        Text(
          byEmail ? 'We will email you a link to choose a new password.' : 'Confirm the phone number you registered with, then choose a new password.',
        ),
        const SizedBox(height: 18),
        AsyncForm(
          submitLabel: byEmail ? 'Send Reset Link' : 'Reset Password',
          onSubmit: () async {
            final navigator = Navigator.of(context);
            if (byEmail) {
              await service.sendResetEmail(_email.text);
            } else {
              await service.resetWithPhone(
                _email.text,
                _phone.text,
                _password.text,
              );
            }
            if (!context.mounted) return;
            showMessage(
              context,
              byEmail
                  ? 'If that account exists, a reset link is on its way.'
                  : 'Password changed. You can log in now.',
            );
            navigator.pop();
          },
          fields: (submit) => [
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              validator: validateEmail,
              decoration: const InputDecoration(
                labelText: 'Email Address',
                prefixIcon: Icon(Icons.mail_outline_rounded),
              ),
            ),
            if (!byEmail) ...[
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                validator: validatePhone,
                decoration: const InputDecoration(
                  labelText: 'Phone Number',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
              PasswordField(
                controller: _password,
                label: 'New Password',
                onSubmitted: submit,
              ),
            ],
          ],
        ),
      ],
    );
  }
}
