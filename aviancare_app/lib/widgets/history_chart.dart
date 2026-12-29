import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../l10n/language.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'common.dart';

enum Metric {
  temperature('Temperature', '°C'),
  humidity('Humidity', '%'),
  ammonia('Ammonia', 'ppm'),
  feed('Feed', '%'),
  water('Water', '%');

  const Metric(this.label, this.unit);
  final String label;
  final String unit;

  double? of(HistorySample s) => switch (this) {
    temperature => s.temperature,
    humidity => s.humidity,
    ammonia => s.ammonia,
    feed => s.feed,
    water => s.water,
  };
}

class HistoryChart extends StatefulWidget {
  const HistoryChart({super.key, required this.samples});
  final List<HistorySample> samples;
  @override
  State<HistoryChart> createState() => _HistoryChartState();
}

class _HistoryChartState extends State<HistoryChart> {
  Metric _metric = Metric.temperature;
  int _hours = 1;

  String _clock(double ms) {
    final t = DateTime.fromMillisecondsSinceEpoch(ms.toInt());
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final from = DateTime.now().subtract(Duration(hours: _hours));
    final spots = <FlSpot>[];
    final values = <double>[];
    DateTime? previous;
    for (final s in widget.samples) {
      if (s.time.isBefore(from)) continue;
      final v = _metric.of(s);
      if (v == null) {
        if (spots.isNotEmpty && spots.last != FlSpot.nullSpot) {
          spots.add(FlSpot.nullSpot);
        }
        continue;
      }
      // Break the line where nothing was recorded.
      if (previous != null &&
          s.time.difference(previous) > const Duration(minutes: 5)) {
        spots.add(FlSpot.nullSpot);
      }
      previous = s.time;
      values.add(v);
      spots.add(FlSpot(s.time.millisecondsSinceEpoch.toDouble(), v));
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // On a narrow phone the period buttons move below the name.
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 4,
                children: [
                  DropdownButtonHideUnderline(
                    child: DropdownButton<Metric>(
                      value: _metric,
                      isDense: true,
                      items: [
                        for (final m in Metric.values)
                          DropdownMenuItem(value: m, child: Text(tr(m.label))),
                      ],
                      onChanged: (m) => setState(() => _metric = m!),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final h in const [1, 6, 24])
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: ChoiceChip(
                            label: Text(tr('${h}h')),
                            showCheckmark: false,
                            selected: _hours == h,
                            onSelected: (_) => setState(() => _hours = h),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (values.length < 2)
              const Center(
                child: EmptyState(
                  Icons.show_chart_rounded,
                  'Readings are recorded while the app is open. The chart appears shortly.',
                ),
              )
            else ...[
              SizedBox(height: 170, child: _chart(spots, values)),
              const SizedBox(height: 10),
              Row(
                children: [
                  _stat('Low', values.reduce(min)),
                  const SizedBox(width: 8),
                  _stat(
                    'Average',
                    values.reduce((a, b) => a + b) / values.length,
                  ),
                  const SizedBox(width: 8),
                  _stat('High', values.reduce(max)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _stat(String label, double v) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(tr(label), style: const TextStyle(fontSize: 12)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _format(v),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  String _format(double v) => '${v.toStringAsFixed(1)} ${_metric.unit}';

  Widget _chart(List<FlSpot> spots, List<double> values) {
    final low = values.reduce((a, b) => a < b ? a : b);
    final high = values.reduce((a, b) => a > b ? a : b);
    final pad = ((high - low) * 0.15).clamp(1.0, 20.0);
    final minY = (low - pad).floorToDouble(),
        maxY = (high + pad).ceilToDouble();
    final points = spots.where((s) => s != FlSpot.nullSpot);
    final minX = points.first.x, maxX = points.last.x;
    const style = TextStyle(fontSize: 10.5, color: AppColors.textSecondary);
    const none = AxisTitles();
    return LineChart(
      duration: Duration.zero,
      LineChartData(
        minY: minY,
        maxY: maxY,
        minX: minX,
        maxX: maxX,
        // Count label positions from the edges, so that none overlap.
        baselineX: minX,
        baselineY: minY,
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: (maxY - minY) / 4,
          getDrawingHorizontalLine: (_) =>
              const FlLine(color: AppColors.border, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          topTitles: none,
          rightTitles: none,
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 38,
              interval: (maxY - minY) / 4,
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                child: Text(v.toStringAsFixed(1), style: style),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: (maxX - minX) / 2,
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                child: Text(_clock(v), style: style),
              ),
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipColor: (_) => AppColors.primaryDeep,
            getTooltipItems: (touched) => [
              for (final s in touched)
                LineTooltipItem(
                  '${_format(s.y)}\n${_clock(s.x)}',
                  const TextStyle(color: Colors.white, fontSize: 12),
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            color: AppColors.primary,
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.primary.withValues(alpha: .28),
                  AppColors.primary.withValues(alpha: .02),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
