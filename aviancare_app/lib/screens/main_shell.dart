import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/language.dart';
import '../models/models.dart';
import '../services/notifier.dart';
import '../state/advisor_controller.dart';
import '../state/auth_controller.dart';
import '../state/coop_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/advisor_popup.dart';
import '../widgets/status_banner.dart';
import 'alerts_screen.dart';
import 'care_screen.dart';
import 'dashboard_screen.dart';
import 'monitoring_screen.dart';
import 'profile_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.auth,
    required this.coop,
    required this.advisor,
    this.notifier,
  });
  final AuthController auth;
  final CoopController coop;
  final AdvisorController advisor;
  final Notifier? notifier;
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;
  bool _hygiene = false;
  late final StreamSubscription<CoopAlert> _alerts;
  late final AppLifecycleListener _lifecycle;

  static const _titles = [
    'AvianCare',
    'Monitoring',
    'Cooling & Hygiene',
    'Profile',
  ];

  @override
  void initState() {
    super.initState();
    _alerts = widget.coop.newAlerts.listen(_popUp);
    _lifecycle = AppLifecycleListener(
      onResume: widget.coop.refresh,
      onHide: widget.coop.flush,
    );
    widget.notifier?.tapped.addListener(_onNotificationTap);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onNotificationTap());
  }

  @override
  void dispose() {
    widget.notifier?.tapped.removeListener(_onNotificationTap);
    _alerts.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _onNotificationTap() {
    final tapped = widget.notifier?.tapped;
    if (!mounted || tapped == null || !tapped.value) return;
    tapped.value = false;
    Navigator.popUntil(context, (r) => r.isFirst);
    _openAlerts();
  }

  void _popUp(CoopAlert a) {
    if (!mounted) return;
    final notifier = widget.notifier;
    if (notifier != null) {
      notifier.show(a);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        persist: false,
        backgroundColor: a.severity == StatusLevel.critical
            ? AppColors.critical
            : AppColors.primaryDeep,
        content: Text('${tr(a.title)}: ${tr(a.message)}'),
        action: SnackBarAction(
          label: tr('View'),
          textColor: AppColors.accent,
          onPressed: _openAlerts,
        ),
      ),
    );
  }

  void _openAlerts() {
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => AlertsScreen(coop: widget.coop)),
    );
  }

  void _openAdvisor() => showAdvisor(
    context,
    advisor: widget.advisor,
    coop: widget.coop,
    user: widget.auth.user!,
  );

  void _go(int tab, {bool hygiene = false}) => setState(() {
    _tab = tab;
    if (tab == 2) _hygiene = hygiene;
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.coop, widget.auth, widget.advisor]),
    builder: (context, _) {
      final user = widget.auth.user;
      if (user == null) return const SizedBox.shrink(); // signing out
      final coop = widget.coop;
      final issues = coop.issues;
      final page = switch (coop.level) {
        StatusLevel.normal => AppColors.background,
        StatusLevel.warning => AppColors.warningPage,
        StatusLevel.critical => AppColors.criticalPage,
      };
      return Scaffold(
        backgroundColor: page,
        appBar: AppBar(
          backgroundColor: page,
          centerTitle: false,
          toolbarHeight: 66,
          titleSpacing: 20,
          title: Text(
            tr(_titles[_tab]),
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 25,
              letterSpacing: -0.8,
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: IconButton(
                onPressed: _openAlerts,
                tooltip: tr('Alerts'),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.surface,
                  fixedSize: const Size.square(46),
                ),
                icon: Badge(
                  isLabelVisible: coop.unread > 0,
                  label: Text('${coop.unread}'),
                  backgroundColor: coop.level == StatusLevel.normal
                      ? AppColors.critical
                      : AppColors.criticalBanner,
                  child: const Icon(Icons.notifications_outlined, size: 26),
                ),
              ),
            ),
          ],
        ),
        body: Stack(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                // Text placed directly on the page must stay readable on orange and red.
                child: DefaultTextStyle.merge(
                  style: const TextStyle(color: AppColors.textPrimary),
                  child: Column(
                    children: [
                      StatusBanner(issues: issues, onTap: _openAlerts),
                      Expanded(
                        child: IndexedStack(
                          index: _tab,
                          children: [
                            DashboardScreen(
                              coop: coop,
                              user: user,
                              onNavigate: _go,
                              onOpenAlerts: _openAlerts,
                            ),
                            MonitoringScreen(coop: coop),
                            CareScreen(
                              coop: coop,
                              showHygiene: _hygiene,
                              onChanged: (v) => setState(() => _hygiene = v),
                            ),
                            ProfileScreen(
                              auth: widget.auth,
                              user: user,
                              coop: coop,
                              advisor: widget.advisor,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            AdvisorBubble(onTap: _openAdvisor),
          ],
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: _navCorners,
            boxShadow: [
              BoxShadow(
                color: AppColors.primaryDeep.withValues(alpha: .12),
                blurRadius: 18,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: _navCorners,
            child: NavigationBar(
              height: 74,
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard_rounded),
                  label: tr('Home'),
                ),
                NavigationDestination(
                  icon: Icon(Icons.sensors_outlined),
                  selectedIcon: Icon(Icons.sensors_rounded),
                  label: tr('Monitor'),
                ),
                NavigationDestination(
                  icon: Icon(Icons.health_and_safety_outlined),
                  selectedIcon: Icon(Icons.health_and_safety_rounded),
                  label: tr('Care'),
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: tr('Profile'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

const _navCorners = BorderRadius.vertical(top: Radius.circular(26));
