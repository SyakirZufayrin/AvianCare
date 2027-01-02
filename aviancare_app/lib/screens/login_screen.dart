import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/language.dart';
import '../state/auth_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/coop_banner.dart';
import '../widgets/language_picker.dart';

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
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    // A phone shows the scene edge to edge, a tablet a centred card.
    final wide = screen.width >= 560;
    return AnnotatedRegion(
      value: wide ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: wide ? AppColors.background : AppColors.surface,
        body: wide
            ? Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: SizedBox(
                    width: 460,
                    child: Card(
                      clipBehavior: Clip.antiAlias,
                      child: _panel(270),
                    ),
                  ),
                ),
              )
            : SingleChildScrollView(
                child: _panel(
                  MediaQuery.paddingOf(context).top +
                      (screen.height * .34).clamp(200, 300),
                ),
              ),
      ),
    );
  }

  Widget _panel(double sceneHeight) => Stack(
    children: [
      SizedBox(
        height: sceneHeight,
        width: double.infinity,
        child: FarmBackdrop(
          covered: 24,
          child: SafeArea(
            bottom: false,
            child: Align(
              alignment: Alignment(-1, -.35),
              child: Padding(
                padding: EdgeInsets.only(left: 24),
                child: FractionallySizedBox(
                  widthFactor: .56,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        child: Text(
                          tr('AvianCare'),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 38,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1.2,
                          ),
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        tr(
                          'An IoT-Based Smart Coop System Application for '
                          'Sustainable Household Egg Production',
                        ),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      const Positioned(
        top: 0,
        right: 0,
        child: SafeArea(
          bottom: false,
          child: Padding(padding: EdgeInsets.all(14), child: LanguageToggle()),
        ),
      ),
      Container(
        margin: EdgeInsets.only(top: sceneHeight - 32),
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('Welcome back'),
              style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w800,
                letterSpacing: -.6,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(tr('Sign in to monitor your coop')),
            const SizedBox(height: 22),
            AsyncForm(
              submitLabel: 'Log In',
              onSubmit: () => widget.auth.signIn(_email.text, _password.text),
              fields: (submit) => [
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  validator: validateEmail,
                  decoration: InputDecoration(
                    labelText: tr('Email Address'),
                    prefixIcon: Icon(Icons.mail_outline_rounded),
                  ),
                ),
                PasswordField(
                  controller: _password,
                  label: 'Password',
                  validator: (v) =>
                      (v ?? '').isEmpty ? tr('Enter your password') : null,
                  onSubmitted: submit,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: () => _open(
                  ResetPasswordScreen(auth: widget.auth, email: _email.text),
                ),
                child: Text(tr('Forgot Password?')),
              ),
            ),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(tr('New user?')),
                TextButton(
                  onPressed: () => _open(RegisterScreen(auth: widget.auth)),
                  child: Text(tr('Create Account')),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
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
    icon: Icons.person_add_alt_1_rounded,
    intro: 'A few details and your coop is ready to monitor.',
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
            decoration: InputDecoration(
              labelText: tr('Full Name'),
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
          ),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            validator: validateEmail,
            decoration: InputDecoration(
              labelText: tr('Email Address'),
              prefixIcon: Icon(Icons.mail_outline_rounded),
            ),
          ),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            validator: validatePhone,
            decoration: InputDecoration(
              labelText: tr('Phone Number'),
              helperText: widget.auth.service.resetsByEmail
                  ? null
                  : tr('Used to reset your password if you forget it'),
              helperMaxLines: 2,
              prefixIcon: const Icon(Icons.phone_outlined),
            ),
          ),
          PasswordField(controller: _password, label: 'Password'),
          PasswordField(
            controller: _confirm,
            label: 'Confirm Password',
            validator: (v) =>
                v == _password.text ? null : tr('Passwords do not match'),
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
      icon: Icons.lock_reset_rounded,
      intro: byEmail ? 'We will email you a link to choose a new password.' : 'Confirm the phone number you registered with, then choose a new password.',
      children: [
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
              decoration: InputDecoration(
                labelText: tr('Email Address'),
                prefixIcon: Icon(Icons.mail_outline_rounded),
              ),
            ),
            if (!byEmail) ...[
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                validator: validatePhone,
                decoration: InputDecoration(
                  labelText: tr('Phone Number'),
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
