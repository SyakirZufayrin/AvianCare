import 'dart:math';

import 'package:flutter/material.dart';

import '../logic/coop_rules.dart';
import '../models/models.dart';
import '../state/coop_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/status_widgets.dart';

class CareScreen extends StatelessWidget {
  const CareScreen({
    super.key,
    required this.coop,
    required this.showHygiene,
    required this.onChanged,
  });
  final CoopController coop;
  final bool showHygiene;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
              value: false,
              icon: Icon(Icons.ac_unit_rounded, size: 17),
              label: Text('Cooling'),
            ),
            ButtonSegment(
              value: true,
              icon: Icon(Icons.cleaning_services_rounded, size: 17),
              label: Text('Hygiene'),
            ),
          ],
          selected: {showHygiene},
          onSelectionChanged: (s) => onChanged(s.first),
        ),
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: coop.refresh,
          // The history fills the rest of the screen and scrolls by itself.
          // Where little room is left, the page scrolls to reach it.
          child: CustomScrollView(
            key: ValueKey(showHygiene),
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
                sliver: SliverList.list(
                  children: showHygiene ? _hygiene(context) : _cooling(context),
                ),
              ),
              SliverLayoutBuilder(
                builder: (_, c) => SliverToBoxAdapter(
                  child: SizedBox(
                    height: max(
                      260,
                      c.viewportMainAxisExtent - c.precedingScrollExtent,
                    ),
                    child: ListView(
                      primary: false,
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                      children: showHygiene ? _cleanings() : _activity(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );

  List<Widget> _cooling(BuildContext context) {
    final r = coop.reading;
    return [
      _hero(
        label: 'Coop temperature',
        value: r?.temperature,
        unit: '°C',
        icon: Icons.wind_power_rounded,
        colors: r?.fanOn == true
            ? AppColors.warmGradient
            : AppColors.heroGradient,
        note:
            'The fan starts above ${CoopRules.fanOnAbove.toStringAsFixed(0)}°C',
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          _actuator(
            Icons.wind_power_rounded,
            'Cooling fan',
            'Cools the coop',
            r?.fanOn,
          ),
          const SizedBox(width: 10),
          _actuator(
            Icons.water_rounded,
            'Water pump',
            'Refills the tank',
            r?.pumpOn,
          ),
        ],
      ),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.infoBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          'The ESP32 controls both by itself, even when this app is closed. '
          'The pump starts at ${CoopRules.pumpOnAt.toStringAsFixed(0)}% water '
          'and stops at ${CoopRules.pumpOffAt.toStringAsFixed(0)}%.',
          style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
        ),
      ),
      const SizedBox(height: 20),
      SectionHeader(
        title: 'Recent activity',
        actionLabel: 'Clear',
        onAction: coop.events.isEmpty ? null : () => _clearActivity(context),
      ),
    ];
  }

  List<Widget> _activity() => [
    if (coop.events.isEmpty)
      const Card(
        child: EmptyState(
          Icons.history_rounded,
          'Fan and pump activity will be listed here.',
        ),
      ),
    for (final e in coop.events)
      _record(
        e.isFan ? Icons.wind_power_rounded : Icons.water_rounded,
        e.on ? AppColors.warning : AppColors.primary,
        '${e.isFan ? 'Fan' : 'Pump'} turned ${e.on ? 'on' : 'off'}',
        e.value == null
            ? formatDateTime(e.time)
            : e.isFan
            ? 'At ${e.value!.toStringAsFixed(1)}°C'
            : 'Water at ${e.value!.round()}%',
        e.time,
      ),
  ];

  List<Widget> _hygiene(BuildContext context) {
    final r = coop.reading;
    final (label, level) = hygieneDisplay(coop.hygiene);
    final last = coop.lastCleaned;
    return [
      _hero(
        label: 'Ammonia · MQ-137',
        value: r?.ammonia,
        unit: 'ppm',
        icon: Icons.air_rounded,
        colors: switch (coop.hygiene) {
          HygieneStatus.moderate => AppColors.warmGradient,
          HygieneStatus.poor => AppColors.dangerGradient,
          _ => AppColors.heroGradient,
        },
        note: r?.ammonia == null
            ? 'No ammonia reading. Follow the cleaning schedule below.'
            : 'Hygiene: $label',
      ),
      const SizedBox(height: 14),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Cleaning schedule',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  StatusBadge(
                    label: coop.cleaningDue || level == StatusLevel.critical
                        ? 'Due now'
                        : 'On track',
                    level: coop.cleaningDue || level == StatusLevel.critical
                        ? StatusLevel.critical
                        : StatusLevel.normal,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Last cleaned: ${last == null ? 'not recorded yet' : formatDateTime(last)}',
              ),
              Text('Next cleaning: ${formatDateTime(coop.nextCleaning)}'),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: () => _recordCleaning(context),
                icon: const Icon(Icons.cleaning_services_rounded),
                label: const Text('Record cleaning'),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 20),
      const SectionHeader(title: 'Cleaning history'),
    ];
  }

  List<Widget> _cleanings() => [
    if (coop.cleanings.isEmpty)
      const Card(
        child: EmptyState(
          Icons.cleaning_services_outlined,
          'Cleanings you record will be listed here.',
        ),
      ),
    for (final c in coop.cleanings)
      _record(
        Icons.check_rounded,
        AppColors.normal,
        c.note.isEmpty ? 'Coop cleaned' : c.note,
        '${formatDateTime(c.time)}${c.ammonia == null ? '' : ' · ${c.ammonia!.toStringAsFixed(1)} ppm before'}',
        c.time,
      ),
  ];

  Future<void> _clearActivity(BuildContext context) async {
    if (await confirmDelete(context, 'Clear recent activity?', 'Clear')) {
      coop.clearEvents();
    }
  }

  Future<void> _recordCleaning(BuildContext context) async {
    final note = await showAppSheet<String>(
      context,
      'Record cleaning',
      (_) => const _CleaningForm(),
    );
    if (note == null) return;
    coop.recordCleaning(note);
    if (context.mounted) showMessage(context, 'Cleaning recorded.');
  }

  Widget _hero({
    required String label,
    required double? value,
    required String unit,
    required IconData icon,
    required List<Color> colors,
    required String note,
  }) => GradientCard(
    colors: colors,
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Colors.white)),
              Text(
                value == null ? '—' : '${value.toStringAsFixed(1)} $unit',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                note,
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ],
          ),
        ),
        Icon(icon, color: Colors.white70, size: 52),
      ],
    ),
  );

  Widget _actuator(IconData icon, String name, String detail, bool? on) {
    final active = on == true;
    final fg = active ? Colors.white : AppColors.textPrimary;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: active ? AppColors.warning : AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: active ? AppColors.warning : AppColors.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: fg),
                Text(
                  on == null
                      ? '—'
                      : on
                      ? 'ON'
                      : 'OFF',
                  style: TextStyle(color: fg, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              name,
              style: TextStyle(color: fg, fontWeight: FontWeight.w700),
            ),
            Text(
              detail,
              style: TextStyle(
                fontSize: 12,
                color: active ? Colors.white : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _record(
    IconData icon,
    Color color,
    String title,
    String detail,
    DateTime time,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Card(
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(title),
        subtitle: Text(detail),
        trailing: Text(formatTimeAgo(time)),
      ),
    ),
  );
}

class _CleaningForm extends StatefulWidget {
  const _CleaningForm();
  @override
  State<_CleaningForm> createState() => _CleaningFormState();
}

class _CleaningFormState extends State<_CleaningForm> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      TextField(
        controller: _note,
        maxLength: 120,
        decoration: const InputDecoration(
          labelText: 'Note (optional)',
          hintText: 'Tray cleaned, bedding replaced',
        ),
      ),
      const SizedBox(height: 10),
      ElevatedButton(
        onPressed: () => Navigator.pop(context, _note.text),
        child: const Text('Save'),
      ),
    ],
  );
}
