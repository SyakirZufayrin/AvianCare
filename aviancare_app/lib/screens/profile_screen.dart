import 'package:flutter/material.dart';

import '../l10n/language.dart';
import '../models/models.dart';
import '../state/advisor_controller.dart';
import '../state/auth_controller.dart';
import '../state/coop_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/language_picker.dart';
import '../widgets/source_sheets.dart';
import '../widgets/status_widgets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.auth,
    required this.user,
    required this.coop,
    required this.advisor,
  });
  final AuthController auth;
  final UserProfile user;
  final CoopController coop;
  final AdvisorController advisor;

  void _open(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

  Future<void> _signOut(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Log out?')),
        content: Text(tr('Your coop history stays on this device.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Log Out')),
          ),
        ],
      ),
    );
    if (yes == true) await auth.signOut();
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(18, 4, 18, 96),
    children: [
      GradientCard(
        colors: AppColors.heroGradient,
        child: Row(
          children: [
            const AvianCareLogo(size: 72),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.fullName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(user.email, style: const TextStyle(color: Colors.white)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _fact(Icons.home_rounded, user.coopName),
                      _fact(Icons.egg_rounded, tr('${user.henCount} hens')),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      const SectionHeader(title: 'Account'),
      const SizedBox(height: 10),
      Card(
        child: Column(
          children: [
            _item(
              Icons.edit_rounded,
              AppColors.primary,
              'Edit profile',
              'Name, phone and coop details',
              () => _open(context, _EditProfile(auth: auth, user: user)),
            ),
            _item(
              Icons.lock_rounded,
              AppColors.normal,
              'Change password',
              null,
              () => _open(context, _ChangePassword(auth: auth)),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      const SectionHeader(title: 'Settings'),
      const SizedBox(height: 10),
      Card(
        child: Column(
          children: [
            _item(
              Icons.translate_rounded,
              AppColors.normal,
              'Language',
              language.value.label,
              () => showLanguageSheet(context),
            ),
            _item(
              Icons.cloud_rounded,
              AppColors.info,
              'Data source',
              coop.mode == SourceMode.demo ? 'Demo data' : 'ESP32 (Firebase)',
              () => showSourceSheet(context, coop),
            ),
            _item(
              Icons.auto_awesome_rounded,
              AppColors.warning,
              'Gemini API key',
              advisor.hasKey ? 'Set' : 'Not set, basic tips only',
              () => showAppSheet<void>(
                context,
                'Gemini API key',
                (_) => _GeminiKeyForm(advisor),
              ),
            ),
            SwitchListTile(
              secondary: const IconBadge(
                Icons.notifications_rounded,
                AppColors.critical,
              ),
              title: Text(tr('Phone notifications')),
              subtitle: Text(
                tr(
                  'Vibrate and sound when action is needed. With the ESP32 as data source, also while the app is closed.',
                ),
              ),
              value: coop.settings.popupsEnabled,
              onChanged: coop.setPopups,
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      OutlinedButton.icon(
        onPressed: () => _signOut(context),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.critical,
          backgroundColor: AppColors.criticalBg,
          side: BorderSide.none,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          minimumSize: const Size.fromHeight(56),
        ),
        icon: const Icon(Icons.logout_rounded),
        label: Text(tr('Log Out')),
      ),
    ],
  );

  Widget _fact(IconData icon, String text) => Container(
    padding: const EdgeInsets.fromLTRB(8, 5, 11, 5),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .14),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: Colors.white),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 12.5),
          ),
        ),
      ],
    ),
  );

  Widget _item(
    IconData icon,
    Color color,
    String title,
    String? subtitle,
    VoidCallback onTap,
  ) => ListTile(
    leading: IconBadge(icon, color),
    title: Text(tr(title)),
    subtitle: subtitle == null ? null : Text(tr(subtitle)),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}

class _EditProfile extends StatefulWidget {
  const _EditProfile({required this.auth, required this.user});
  final AuthController auth;
  final UserProfile user;
  @override
  State<_EditProfile> createState() => _EditProfileState();
}

class _EditProfileState extends State<_EditProfile> {
  late final _name = TextEditingController(text: widget.user.fullName);
  late final _phone = TextEditingController(text: widget.user.phone);
  late final _coop = TextEditingController(text: widget.user.coopName);
  late final _hens = TextEditingController(text: '${widget.user.henCount}');

  @override
  void dispose() {
    for (final c in [_name, _phone, _coop, _hens]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
    title: 'Edit profile',
    icon: Icons.edit_rounded,
    intro: 'Your details and your coop.',
    children: [
      AsyncForm(
        submitLabel: 'Save',
        onSubmit: () async {
          await widget.auth.updateProfile(
            widget.user.copyWith(
              fullName: _name.text.trim(),
              phone: _phone.text.trim(),
              coopName: _coop.text.trim(),
              henCount: int.parse(_hens.text.trim()),
            ),
          );
          if (!context.mounted) return;
          showMessage(
            context,
            widget.auth.isUnsynced
                ? 'Saved on this phone. It will be sent to Firebase when you are online.'
                : 'Profile updated.',
          );
          Navigator.pop(context);
        },
        fields: (submit) => [
          TextFormField(
            controller: _name,
            validator: validateRequired('your name'),
            decoration: InputDecoration(
              labelText: tr('Full Name'),
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
          ),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            validator: validatePhone,
            decoration: InputDecoration(
              labelText: tr('Phone Number'),
              prefixIcon: Icon(Icons.phone_outlined),
            ),
          ),
          TextFormField(
            controller: _coop,
            validator: validateRequired('a coop name'),
            decoration: InputDecoration(
              labelText: tr('Coop Name'),
              prefixIcon: Icon(Icons.home_outlined),
            ),
          ),
          TextFormField(
            controller: _hens,
            keyboardType: TextInputType.number,
            onFieldSubmitted: (_) => submit(),
            validator: (v) {
              final n = int.tryParse(v?.trim() ?? '');
              return n == null || n < 1 || n > 10000
                  ? tr('Enter the number of hens')
                  : null;
            },
            decoration: InputDecoration(
              labelText: tr('Number of Hens'),
              prefixIcon: Icon(Icons.egg_outlined),
            ),
          ),
        ],
      ),
    ],
  );
}

class _ChangePassword extends StatefulWidget {
  const _ChangePassword({required this.auth});
  final AuthController auth;
  @override
  State<_ChangePassword> createState() => _ChangePasswordState();
}

class _ChangePasswordState extends State<_ChangePassword> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
    title: 'Change password',
    icon: Icons.lock_rounded,
    intro: 'Use at least 8 characters.',
    children: [
      AsyncForm(
        submitLabel: 'Change Password',
        onSubmit: () async {
          await widget.auth.changePassword(_current.text, _next.text);
          if (!context.mounted) return;
          showMessage(context, 'Password changed.');
          Navigator.pop(context);
        },
        fields: (submit) => [
          PasswordField(
            controller: _current,
            label: 'Current Password',
            validator: (v) =>
                (v ?? '').isEmpty ? tr('Enter your current password') : null,
          ),
          PasswordField(controller: _next, label: 'New Password'),
          PasswordField(
            controller: _confirm,
            label: 'Confirm New Password',
            validator: (v) =>
                v == _next.text ? null : tr('Passwords do not match'),
            onSubmitted: submit,
          ),
        ],
      ),
    ],
  );
}

class _GeminiKeyForm extends StatefulWidget {
  const _GeminiKeyForm(this.advisor);
  final AdvisorController advisor;
  @override
  State<_GeminiKeyForm> createState() => _GeminiKeyFormState();
}

class _GeminiKeyFormState extends State<_GeminiKeyForm> {
  late final _key = TextEditingController(
    text: widget.advisor.settings.geminiKey,
  );

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AsyncForm(
    submitLabel: 'Save',
    onSubmit: () async {
      final navigator = Navigator.of(context);
      await widget.advisor.setKey(_key.text);
      navigator.pop();
    },
    fields: (submit) => [
      Text(
        tr(
          'Create a key at aistudio.google.com/apikey. It is stored only on this device. Leave empty to remove it.',
        ),
      ),
      PasswordField(
        controller: _key,
        label: 'API key',
        validator: (_) => null,
        onSubmitted: submit,
      ),
    ],
  );
}
