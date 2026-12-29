import 'package:flutter/material.dart';

import '../l10n/language.dart';
import '../models/models.dart';
import '../services/coop_source.dart';
import '../state/coop_controller.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'status_widgets.dart';

/// One-line description of where readings come from and how fresh they are.
(String, StatusLevel) sourceDisplay(CoopController c) {
  final seen = c.lastSeen;
  return switch (c.status) {
    DeviceStatus.live => (
      c.mode == SourceMode.demo ? 'Demo data' : 'Live from ESP32',
      StatusLevel.normal,
    ),
    DeviceStatus.checking => ('Checking device…', StatusLevel.warning),
    DeviceStatus.offline => (
      seen == null
          ? 'Device offline'
          : 'Device offline · last seen ${formatTimeAgo(seen).toLowerCase()}',
      StatusLevel.critical,
    ),
    DeviceStatus.unreachable => ('No connection', StatusLevel.critical),
  };
}

void showScenarioSheet(BuildContext context, CoopController coop) =>
    showAppSheet<void>(
      context,
      'Demo conditions',
      (ctx) => Column(
        children: [
          for (final s in DemoScenario.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: _scenarioBadge(s),
              title: Text(tr(s.label)),
              subtitle: Text(tr(s.detail)),
              trailing: coop.scenario == s
                  ? const Icon(Icons.check_circle, color: AppColors.primary)
                  : null,
              onTap: () {
                Navigator.pop(ctx);
                coop.setScenario(s);
              },
            ),
        ],
      ),
    );

Widget _scenarioBadge(DemoScenario s) => switch (s) {
  DemoScenario.normal => const IconBadge(Icons.check_rounded, AppColors.normal),
  DemoScenario.hotWeather => const IconBadge(
    Icons.wb_sunny_rounded,
    AppColors.warning,
  ),
  DemoScenario.poorHygiene => const IconBadge(
    Icons.air_rounded,
    AppColors.critical,
  ),
  DemoScenario.lowResources => const IconBadge(
    Icons.water_drop_rounded,
    AppColors.info,
  ),
  DemoScenario.noAmmoniaSensor => const IconBadge(
    Icons.sensors_off_rounded,
    AppColors.accentDark,
  ),
  DemoScenario.deviceOffline => const IconBadge(
    Icons.wifi_off_rounded,
    AppColors.textSecondary,
  ),
};

void showSourceSheet(BuildContext context, CoopController coop) =>
    showAppSheet<void>(context, 'Data source', (_) => _SourceForm(coop));

class _SourceForm extends StatefulWidget {
  const _SourceForm(this.coop);
  final CoopController coop;
  @override
  State<_SourceForm> createState() => _SourceFormState();
}

class _SourceFormState extends State<_SourceForm> {
  late SourceMode _mode = widget.coop.mode;
  late final _url = TextEditingController(
    text: widget.coop.settings.databaseUrl,
  );
  late final _secret = TextEditingController(
    text: widget.coop.settings.databaseSecret,
  );

  @override
  void dispose() {
    _url.dispose();
    _secret.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AsyncForm(
    submitLabel: 'Save',
    onSubmit: () async {
      final navigator = Navigator.of(context);
      final firebase = _mode == SourceMode.firebase;
      await widget.coop.switchSource(
        _mode,
        url: firebase ? _url.text : null,
        secret: firebase ? _secret.text : null,
      );
      navigator.pop();
    },
    fields: (_) => [
      SegmentedButton<SourceMode>(
        segments: [
          ButtonSegment(value: SourceMode.demo, label: Text(tr('Demo'))),
          ButtonSegment(
            value: SourceMode.firebase,
            label: Text(tr('ESP32 (Firebase)')),
          ),
        ],
        selected: {_mode},
        onSelectionChanged: (s) => setState(() => _mode = s.first),
      ),
      Text(
        tr(
          _mode == SourceMode.demo
              ? 'Simulated readings that behave like the real coop. Demo history is kept apart from real history.'
              : 'Reads what the ESP32 writes to Firebase Realtime Database.',
        ),
      ),
      if (_mode == SourceMode.firebase) ...[
        TextFormField(
          controller: _url,
          keyboardType: TextInputType.url,
          validator: (v) {
            final problem = FirebaseCoopSource.validateUrl(v ?? '');
            return problem == null ? null : tr(problem);
          },
          decoration: InputDecoration(labelText: tr('Database URL')),
        ),
        PasswordField(
          controller: _secret,
          label: 'Database secret (optional)',
          validator: (_) => null,
        ),
      ],
    ],
  );
}
