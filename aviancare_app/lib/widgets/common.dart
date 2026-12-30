import 'package:flutter/material.dart';

import '../l10n/language.dart';
import '../models/models.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'status_widgets.dart';

void showMessage(BuildContext context, String text) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(tr(text)), behavior: SnackBarBehavior.floating),
      );

String? validateEmail(String? v) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim() ?? '')
    ? null
    : tr('Enter a valid email address');
String? validatePassword(String? v) =>
    (v?.length ?? 0) < 8 ? tr('Use at least 8 characters') : null;
String? validatePhone(String? v) =>
    (v ?? '').replaceAll(RegExp(r'\D'), '').length < 9
    ? tr('Enter a valid phone number')
    : null;
String? Function(String?) validateRequired(String label) =>
    (v) => (v?.trim().isEmpty ?? true) ? tr('Enter $label') : null;

(Color, Color) levelColors(StatusLevel level) => switch (level) {
  StatusLevel.normal => (AppColors.normal, AppColors.normalBg),
  StatusLevel.warning => (AppColors.warning, AppColors.warningBg),
  StatusLevel.critical => (AppColors.critical, AppColors.criticalBg),
};

String levelLabel(StatusLevel level) => switch (level) {
  StatusLevel.normal => 'Normal',
  StatusLevel.warning => 'Warning',
  StatusLevel.critical => 'Critical',
};

(String, StatusLevel) hygieneDisplay(HygieneStatus s) => switch (s) {
  HygieneStatus.good => ('Good', StatusLevel.normal),
  HygieneStatus.moderate => ('Clean soon', StatusLevel.warning),
  HygieneStatus.poor => ('Clean now', StatusLevel.critical),
  HygieneStatus.unknown => ('No sensor data', StatusLevel.warning),
};

String formatDateTime(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(t.day)}/${two(t.month)}/${t.year} ${two(t.hour)}:${two(t.minute)}';
}

/// The time to the second, with the date unless it is today.
String formatClock(DateTime t) {
  final now = DateTime.now();
  final today = t.year == now.year && t.month == now.month && t.day == now.day;
  final seconds = ':${t.second.toString().padLeft(2, '0')}';
  final full = formatDateTime(t);
  return '${today ? full.split(' ').last : full}$seconds';
}

class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    this.validator = validatePassword,
    this.onSubmitted,
  });
  final TextEditingController controller;
  final String label;
  final FormFieldValidator<String> validator;
  final VoidCallback? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    obscureText: _hidden,
    validator: widget.validator,
    textInputAction: widget.onSubmitted == null
        ? TextInputAction.next
        : TextInputAction.done,
    onFieldSubmitted: (_) => widget.onSubmitted?.call(),
    decoration: InputDecoration(
      labelText: tr(widget.label),
      prefixIcon: const Icon(Icons.lock_outline_rounded),
      suffixIcon: IconButton(
        tooltip: tr(_hidden ? 'Show password' : 'Hide password'),
        onPressed: () => setState(() => _hidden = !_hidden),
        icon: Icon(
          _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        ),
      ),
    ),
  );
}

/// A validated form that shows progress and errors while it submits.
class AsyncForm extends StatefulWidget {
  const AsyncForm({
    super.key,
    required this.fields,
    required this.submitLabel,
    required this.onSubmit,
  });

  /// Receives the submit callback, for the last field's keyboard action.
  final List<Widget> Function(VoidCallback submit) fields;
  final String submitLabel;
  final Future<void> Function() onSubmit;

  @override
  State<AsyncForm> createState() => _AsyncFormState();
}

class _AsyncFormState extends State<AsyncForm> {
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    // Let the progress indicator appear before the password is hashed.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    String? error;
    try {
      await widget.onSubmit();
    } on AuthException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Something went wrong. Please try again.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final f in widget.fields(_submit)) ...[
          f,
          const SizedBox(height: 14),
        ],
        if (_error != null) ...[
          Text(
            tr(_error!),
            style: const TextStyle(
              color: AppColors.critical,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
        ],
        ElevatedButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : Text(tr(widget.submitLabel)),
        ),
      ],
    ),
  );
}

/// A scrollable page of forms or settings, kept readable on wide screens.
class FormPage extends StatelessWidget {
  const FormPage({
    super.key,
    required this.title,
    required this.icon,
    required this.intro,
    required this.children,
  });
  final String title;
  final IconData icon;
  final String intro;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr(title))),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
          children: [
            Center(child: IconBadge(icon, AppColors.primary, size: 68)),
            const SizedBox(height: 12),
            Text(tr(intro), textAlign: TextAlign.center),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 30,
          backgroundColor: AppColors.primaryLight,
          child: Icon(icon, size: 30, color: AppColors.primary),
        ),
        const SizedBox(height: 12),
        Text(
          tr(text),
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
      ],
    ),
  );
}

/// Asks before something is deleted for good.
Future<bool> confirmDelete(
  BuildContext context,
  String title,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(title)),
        content: Text(tr('This cannot be undone.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr(action)),
          ),
        ],
      ),
    ) ??
    false;

/// A scrolling bottom sheet that stays above the keyboard.
Future<T?> showAppSheet<T>(
  BuildContext context,
  String title,
  Widget Function(BuildContext) body,
) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: AppColors.surface,
  builder: (ctx) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      20,
      0,
      20,
      24 + MediaQuery.viewInsetsOf(ctx).bottom,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tr(title),
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 14),
        body(ctx),
      ],
    ),
  ),
);
