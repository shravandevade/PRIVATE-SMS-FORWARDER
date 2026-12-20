import 'package:flutter/material.dart';
import '../../application/app_controller.dart';
import '../../domain/models.dart';
import '../../domain/validators.dart';
import '../theme/app_theme.dart';
import '../widgets/status_widgets.dart';
import 'privacy_center_screen.dart';
import 'rules_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.controller});

  final AppController controller;

  Future<void> _quickLinkAllSms(BuildContext context) async {
    final enabledDest = controller.state.destinations.where((d) => d.enabled).firstOrNull;
    if (enabledDest == null) {
      controller.setSelectedTab(2);
      return;
    }
    final existing = controller.state.rules.where((r) => r.id == 'rule_forward_all').firstOrNull;
    if (existing != null) {
      await controller.saveRule(
        existing.copyWith(enabled: true, destinationIds: {...existing.destinationIds, enabledDest.id}.toList()),
      );
    } else {
      await controller.saveRule(
        ForwardingRule(
          id: 'rule_forward_all',
          name: 'Forward All SMS',
          priority: 50,
          enabled: true,
          profileId: 'all',
          senderCategory: SenderCategory.any,
          actionType: RuleActionType.forward,
          destinationIds: [enabledDest.id],
        ),
      );
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Linked all SMS to ${enabledDest.name}.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final settings = state.settings;
    final stats = state.stats;
    final scheme = Theme.of(context).colorScheme;

    final isActive = settings.masterEnabled && !settings.emergencyStop;
    final enabledDests = state.destinations.where((d) => d.enabled).toList();
    final enabledDestIds = enabledDests.map((d) => d.id).toSet();
    final activeLinkedRules = state.rules
        .where((r) => r.enabled && r.actionType == RuleActionType.forward && r.destinationIds.any(enabledDestIds.contains))
        .toList();
    final primaryDest = enabledDests.firstOrNull;
    final recent = state.activities.take(5).toList();

    final hasSetupGap = !state.permissions.receiveSms ||
        !state.permissions.sendSms ||
        enabledDests.isEmpty ||
        activeLinkedRules.isEmpty;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            const BrandBadge(size: 36),
            const SizedBox(width: 11),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Private SMS Forwarder', style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
                Text(
                  '100% Offline • Zero Tracking',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Privacy Center',
            icon: const Icon(Icons.shield_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => PrivacyCenterScreen(controller: controller)),
            ),
          ),
          IconButton(
            tooltip: 'Refresh status',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: controller.refresh,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: controller.refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 30),
          children: [
            // Signature Animated Hero Card
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: LinearGradient(
                  colors: settings.emergencyStop
                      ? const [Color(0xFF7F1D1D), AppColors.softRed]
                      : isActive
                          ? const [AppColors.deepIndigo, AppColors.indigoCore, AppColors.electricBlue]
                          : const [Color(0xFF1A2234), Color(0xFF2B364E)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (settings.emergencyStop
                            ? AppColors.softRed
                            : isActive
                                ? AppColors.electricBlue
                                : Colors.black)
                        .withValues(alpha: 0.25),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: settings.emergencyStop
                                    ? const Color(0xFFFCA5A5)
                                    : isActive
                                        ? const Color(0xFF6EE7B7)
                                        : Colors.white70,
                                shape: BoxShape.circle,
                                boxShadow: isActive
                                    ? [const BoxShadow(color: Color(0xFF6EE7B7), blurRadius: 8)]
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              settings.emergencyStop
                                  ? 'EMERGENCY STOP'
                                  : isActive
                                      ? 'ACTIVE'
                                      : 'PAUSED',
                              style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.0),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Transform.scale(
                        scale: 1.15,
                        child: Switch(
                          value: isActive,
                          onChanged: controller.setMasterEnabled,
                          activeThumbColor: Colors.white,
                          activeTrackColor: AppColors.modernGreen,
                          inactiveThumbColor: Colors.white70,
                          inactiveTrackColor: Colors.white24,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    settings.emergencyStop
                        ? 'All forwarding halted'
                        : isActive
                            ? 'Listening for incoming SMS'
                            : 'Forwarding is paused',
                    style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800, letterSpacing: -0.6),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    primaryDest != null
                        ? 'Primary target: ${primaryDest.name} (${AppValidators.formatPhoneDisplay(primaryDest.phoneNumber, countryCode: primaryDest.countryCode)})'
                        : 'Add a target mobile number to begin automatic forwarding.',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.86), fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      const _HeroPill(icon: Icons.wifi_off_rounded, label: '100% Offline'),
                      _HeroPill(icon: Icons.contacts_outlined, label: '${enabledDests.length} Target${enabledDests.length == 1 ? '' : 's'}'),
                      _HeroPill(icon: Icons.rule_rounded, label: '${activeLinkedRules.length} Active Rule${activeLinkedRules.length == 1 ? '' : 's'}'),
                    ],
                  ),
                ],
              ),
            ),

            // Smart Setup Readiness Card (auto-hides once everything is wired)
            if (hasSetupGap) ...[
              const SizedBox(height: 14),
              Card(
                color: AppColors.amber.withValues(alpha: 0.09),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                  side: BorderSide(color: AppColors.amber.withValues(alpha: 0.35)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.checklist_rounded, color: AppColors.amber, size: 18),
                          SizedBox(width: 7),
                          Text('Setup Checklist', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (!state.permissions.receiveSms)
                        _SetupRow(label: 'Grant RECEIVE_SMS permission', action: 'Grant', onTap: () => controller.requestPermission('smsReceive')),
                      if (!state.permissions.sendSms)
                        _SetupRow(label: 'Grant SEND_SMS permission', action: 'Grant', onTap: () => controller.requestPermission('smsSend')),
                      if (enabledDests.isEmpty)
                        _SetupRow(label: 'Add an enabled target number', action: 'Add', onTap: () => controller.setSelectedTab(2)),
                      if (enabledDests.isNotEmpty && activeLinkedRules.isEmpty)
                        _SetupRow(label: 'No active rule linked to a target yet', action: 'Link All SMS', onTap: () => _quickLinkAllSms(context)),
                    ],
                  ),
                ),
              ),
            ],

            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: state.profiles.map((p) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            selected: settings.activeProfileId == p.id,
                            label: Text(p.name),
                            onSelected: (_) => controller.saveSettings(settings.copyWith(activeProfileId: p.id)),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                ActionChip(
                  avatar: Icon(
                    settings.emergencyStop ? Icons.play_arrow_rounded : Icons.stop_circle_outlined,
                    size: 16,
                    color: settings.emergencyStop ? AppColors.modernGreen : AppColors.softRed,
                  ),
                  label: Text(settings.emergencyStop ? 'Resume' : 'Stop'),
                  onPressed: () => controller.toggleEmergencyStop(!settings.emergencyStop),
                ),
              ],
            ),

            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: KpiCard(
                    label: 'Forwarded',
                    value: '${stats.totalAccepted}',
                    subtitle: '${stats.delivered} delivered',
                    icon: Icons.check_circle_outline_rounded,
                    accent: AppColors.modernGreen,
                    onTap: () => controller.setSelectedTab(3),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: KpiCard(
                    label: 'Queue',
                    value: '${stats.pendingQueueCount}',
                    subtitle: stats.pendingQueueCount > 0 ? 'Auto-retry armed' : 'All caught up',
                    icon: Icons.schedule_rounded,
                    accent: AppColors.amber,
                    onTap: () => controller.setSelectedTab(3),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: KpiCard(
                    label: 'Failed',
                    value: '${stats.failed}',
                    subtitle: '${stats.failedQueueCount} open',
                    icon: Icons.error_outline_rounded,
                    accent: AppColors.softRed,
                    onTap: () => controller.setSelectedTab(3),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: KpiCard(
                    label: 'Skipped / Blocked',
                    value: '${stats.suppressed}',
                    subtitle: stats.lastActivityMs > 0
                        ? AppValidators.formatRelativeTime(stats.lastActivityMs)
                        : 'No SMS yet',
                    icon: Icons.block_rounded,
                    accent: AppColors.softViolet,
                    onTap: () => controller.setSelectedTab(3),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),
            const SectionHeader(title: 'Quick Actions'),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => showRuleSimulatorSheet(context, controller),
                    icon: const Icon(Icons.science_outlined, size: 17),
                    label: const Text('Simulator'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => controller.setSelectedTab(2),
                    icon: const Icon(Icons.person_add_alt_outlined, size: 17),
                    label: const Text('Targets'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),
            SectionHeader(title: 'Recent Activity', actionLabel: 'View all', onAction: () => controller.setSelectedTab(3)),
            const SizedBox(height: 8),
            if (recent.isEmpty)
              EmptyStateCard(
                icon: Icons.inbox_outlined,
                title: 'No forwarding activity yet',
                description: 'Add a target number, link a rule, and turn forwarding ON. Every incoming SMS event will appear here.',
                actionLabel: 'Open Rule Simulator',
                onAction: () => showRuleSimulatorSheet(context, controller),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (int i = 0; i < recent.length; i++) ...[
                      if (i > 0) const Divider(indent: 68, endIndent: 16),
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                        leading: InitialAvatar(
                          label: recent[i].sender,
                          color: recent[i].status == ForwardingStatus.failed
                              ? AppColors.softRed
                              : recent[i].status == ForwardingStatus.delivered || recent[i].status == ForwardingStatus.sent
                                  ? AppColors.modernGreen
                                  : AppColors.electricBlue,
                          size: 40,
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                recent[i].sender,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            StatusPill(status: recent[i].status),
                          ],
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            '${recent[i].destinationLabel} • ${AppValidators.formatRelativeTime(recent[i].timestampMs)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SetupRow extends StatelessWidget {
  const _SetupRow({required this.label, required this.action, required this.onTap});

  final String label;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          const Icon(Icons.radio_button_unchecked_rounded, size: 15, color: AppColors.amber),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
          FilledButton.tonal(
            onPressed: onTap,
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            ),
            child: Text(action, style: const TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: Colors.white),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
