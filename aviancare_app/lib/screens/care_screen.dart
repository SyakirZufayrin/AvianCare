import 'dart:math';

import 'package:flutter/material.dart';

import '../logic/coop_rules.dart';
import '../l10n/language.dart';
import '../models/models.dart';
import '../state/coop_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'dashboard_screen.dart';
import '../widgets/meters.dart';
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
          segments: [
            ButtonSegment(
              value: false,
              icon: Icon(Icons.ac_unit_rounded, size: 17),
              label: Text(tr('Cooling')),
            ),
            ButtonSegment(
              value: true,
              icon: Icon(Icons.cleaning_services_rounded, size: 17),
              label: Text(tr('Hygiene')),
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
    final r = coop.shown;
    return [
      if (coop.isStale) UpdatedLine(coop: coop),
      _hero(
        label: 'Coop temperature',
        value: r?.temperature,
        unit: '°C',
        icon: r?.fanOn == true
            ? Icons.cyclone_rounded
            : Icons.wind_power_rounded,
        spinning: r?.fanOn == true && !coop.isStale,
        colors: r?.fanOn == true
            ? AppColors.warmGradient
            : AppColors.heroGradient,
        note:
            'The fan starts above ${CoopRules.fanOnAbove.toStringAsFixed(0)}°C '
            'or at ${CoopRules.ammoniaWarning.toStringAsFixed(0)} ppm ammonia',
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          _actuator(
            Icons.wind_power_rounded,
            AppColors.primary,
            'Cooling fan',
            'Cools and airs the coop',
            r?.fanOn,
          ),
          const SizedBox(width: 10),
          _actuator(
            Icons.water_rounded,
            AppColors.info,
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
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            const Icon(Icons.info_rounded, color: AppColors.info),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                tr(
                  'The ESP32 controls both by itself, even when this app is closed. '
                  'The pump starts at ${CoopRules.pumpOnAt.toStringAsFixed(0)}% water '
                  'and stops at ${CoopRules.pumpOffAt.toStringAsFixed(0)}%.',
                ),
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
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
        tr('${e.isFan ? 'Fan' : 'Pump'} turned ${e.on ? 'on' : 'off'}'),
        e.value == null
            ? formatDateTime(e.time)
            : e.byAmmonia
            ? tr('Ammonia ${e.value!.toStringAsFixed(1)} ppm')
            : e.isFan
            ? tr('At ${e.value!.toStringAsFixed(1)}°C')
            : tr('Water at ${e.value!.round()}%'),
        e.time,
      ),
  ];

  List<Widget> _hygiene(BuildContext context) {
    final r = coop.shown;
    final (label, level) = hygieneDisplay(coop.shownHygiene);
    final last = coop.lastCleaned;
    return [
      if (coop.isStale) UpdatedLine(coop: coop),
      _hero(
        label: 'Ammonia · MQ-137',
        value: r?.ammonia,
        unit: 'ppm',
        icon: Icons.air_rounded,
        colors: switch (coop.shownHygiene) {
          HygieneStatus.moderate => AppColors.warmGradient,
          HygieneStatus.poor => AppColors.dangerGradient,
          _ => AppColors.heroGradient,
        },
        note: r?.ammonia == null
            ? 'No ammonia reading. Follow the cleaning schedule below.'
            : 'Hygiene: ${tr(label)}',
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
                  const IconBadge(
                    Icons.event_available_rounded,
                    AppColors.normal,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      tr('Cleaning schedule'),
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
              const SizedBox(height: 14),
              LinearProgressIndicator(
                value: _cleaningProgress,
                minHeight: 9,
                borderRadius: BorderRadius.circular(9),
                backgroundColor: AppColors.border,
                color: coop.cleaningDue ? AppColors.critical : AppColors.normal,
              ),
              const SizedBox(height: 12),
              Text(
                tr(
                  'Last cleaned: ${last == null ? 'not recorded yet' : formatDateTime(last)}',
                ),
              ),
              Text(tr('Next cleaning: ${formatDateTime(coop.nextCleaning)}')),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: () => _recordCleaning(context),
                icon: const Icon(Icons.cleaning_services_rounded),
                label: Text(tr('Record cleaning')),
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
        c.note.isEmpty ? tr('Coop cleaned') : c.note,
        '${formatDateTime(c.time)}${c.ammonia == null ? '' : ' · ${tr('${c.ammonia!.toStringAsFixed(1)} ppm before')}'}',
        c.time,
      ),
  ];

  /// How much of the time between two cleanings has passed.
  double get _cleaningProgress {
    const interval = Duration(days: CoopRules.cleaningIntervalDays);
    final left = coop.nextCleaning.difference(DateTime.now());
    return (1 - left.inMinutes / interval.inMinutes).clamp(0, 1);
  }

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
    bool spinning = false,
  }) => GradientCard(
    colors: colors,
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr(label), style: const TextStyle(color: Colors.white)),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value == null ? '—' : '${value.toStringAsFixed(1)} $unit',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 40,
                    letterSpacing: -1.4,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                tr(note),
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 82,
          height: 82,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .14),
            shape: BoxShape.circle,
          ),
          child: SpinningIcon(icon, spinning: spinning),
        ),
      ],
    ),
  );

  Widget _actuator(
    IconData icon,
    Color color,
    String name,
    String detail,
    bool? on,
  ) {
    final active = on == true;
    return Expanded(
      child: Card(
        color: active ? color : AppColors.surface,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CircleAvatar(
                    radius: 21,
                    backgroundColor: active ? Colors.white : color,
                    child: Icon(icon, color: active ? color : Colors.white),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? Colors.white
                              : AppColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          tr(
                            on == null
                                ? '—'
                                : on
                                ? 'ON'
                                : 'OFF',
                          ),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: active ? color : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                tr(name),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : AppColors.textPrimary,
                ),
              ),
              Text(
                tr(detail),
                style: TextStyle(
                  fontSize: 12.5,
                  color: active ? Colors.white : AppColors.textSecondary,
                ),
              ),
            ],
          ),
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
        leading: IconBadge(icon, color, size: 38),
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
        decoration: InputDecoration(
          labelText: tr('Note (optional)'),
          hintText: tr('Tray cleaned, bedding replaced'),
        ),
      ),
      const SizedBox(height: 10),
      ElevatedButton(
        onPressed: () => Navigator.pop(context, _note.text),
        child: Text(tr('Save')),
      ),
    ],
  );
}
