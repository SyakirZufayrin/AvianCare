import 'package:flutter/material.dart';

import '../state/aviancare_state.dart';
import '../theme/app_theme.dart';
import 'advisor/ai_advisor_screen.dart';
import 'care/cooling_hygiene_screen.dart';
import 'home/dashboard_screen.dart';
import 'monitoring/monitoring_screen.dart';
import 'notifications/notification_screen.dart';
import 'profile/profile_screen.dart';

class MainShell extends StatefulWidget {
  final AvianCareState state;
  const MainShell({super.key, required this.state});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;
  int _careSegment = 0;

  static const _titles = [
    'AvianCare',
    'Monitoring',
    'Cooling & Hygiene',
    'Profile',
  ];

  void _openNotifications() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => NotificationScreen(state: widget.state),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unread = widget.state.unreadNotificationsCount;

    final pages = [
      DashboardScreen(
        state: widget.state,
        onNavigateTab: (i, {bool hygiene = false}) => setState(() {
          _currentIndex = i;
          if (i == 2) _careSegment = hygiene ? 1 : 0;
        }),
        onOpenNotifications: _openNotifications,
      ),
      MonitoringScreen(state: widget.state),
      CoolingHygieneScreen(
        state: widget.state,
        selectedSegment: _careSegment,
        onChanged: (i) => setState(() => _careSegment = i),
      ),
      ProfileScreen(state: widget.state),
    ];

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        toolbarHeight: 66,
        titleSpacing: 20,
        title: Text(
          _titles[_currentIndex],
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 22,
            letterSpacing: -0.8,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              onPressed: _openNotifications,
              tooltip: 'Notifications',
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text('$unread', style: TextStyle(fontSize: 10)),
                backgroundColor: AppColors.critical,
                child: const Icon(Icons.notifications_outlined, size: 26),
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: IndexedStack(index: _currentIndex, children: pages),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: const Border(
            top: BorderSide(color: AppColors.border, width: 1),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: NavigationBar(
          height: 74,
          selectedIndex: _currentIndex < 2 ? _currentIndex : _currentIndex + 1,
          onDestinationSelected: (i) {
            if (i == 2) {
              showAiAdvisorPopup(context, widget.state);
              return;
            }
            setState(() => _currentIndex = i > 2 ? i - 1 : i);
          },
          backgroundColor: Colors.transparent,
          elevation: 0,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.sensors_outlined),
              selectedIcon: Icon(Icons.sensors_rounded),
              label: 'Monitor',
            ),
            NavigationDestination(
              icon: CircleAvatar(
                radius: 17,
                backgroundColor: AppColors.primary,
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 19,
                ),
              ),
              label: 'AI Advisor',
            ),
            NavigationDestination(
              icon: Icon(Icons.health_and_safety_outlined),
              selectedIcon: Icon(Icons.health_and_safety_rounded),
              label: 'Care',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
