import 'package:flutter/material.dart';
import '../../application/app_controller.dart';
import 'activity_queue_screen.dart';
import 'dashboard_screen.dart';
import 'destinations_screen.dart';
import 'rules_screen.dart';
import 'settings_screen.dart';

class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final pendingCount = controller.state.stats.pendingQueueCount;
    final screens = [
      DashboardScreen(controller: controller),
      RulesScreen(controller: controller),
      DestinationsScreen(controller: controller),
      ActivityQueueScreen(controller: controller),
      SettingsScreen(controller: controller),
    ];

    return Scaffold(
      body: IndexedStack(
        index: controller.selectedTab,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: controller.selectedTab,
        onDestinationSelected: controller.setSelectedTab,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Home',
          ),
          const NavigationDestination(
            icon: Icon(Icons.rule_outlined),
            selectedIcon: Icon(Icons.rule_rounded),
            label: 'Rules',
          ),
          const NavigationDestination(
            icon: Icon(Icons.contacts_outlined),
            selectedIcon: Icon(Icons.contacts_rounded),
            label: 'Targets',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: pendingCount > 0,
              label: Text('$pendingCount'),
              child: const Icon(Icons.history_rounded),
            ),
            selectedIcon: Badge(
              isLabelVisible: pendingCount > 0,
              label: Text('$pendingCount'),
              child: const Icon(Icons.history_rounded),
            ),
            label: 'Activity',
          ),
          const NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
