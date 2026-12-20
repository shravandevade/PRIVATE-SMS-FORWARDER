import 'package:flutter/material.dart';
import '../../application/app_controller.dart';
import '../../domain/validators.dart';
import '../theme/app_theme.dart';
import '../widgets/status_widgets.dart';

class PrivacyCenterScreen extends StatelessWidget {
  const PrivacyCenterScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.state;
        final scheme = Theme.of(context).colorScheme;
        final perms = state.permissions;

        return Scaffold(
          appBar: AppBar(title: const Text('Privacy Center')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(
                    colors: [AppColors.deepIndigo, AppColors.softViolet],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.verified_user_rounded, color: Colors.white, size: 22),
                        SizedBox(width: 8),
                        Text(
                          '100% OFFLINE • ZERO TRACKING',
                          style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 0.9),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'This app has no INTERNET permission. Your SMS data can never leave your phone over Wi-Fi or mobile data.',
                      style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700, height: 1.3),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Messages are forwarded solely via cellular SMS to recipients you configure.',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const SectionHeader(title: 'Application Permissions'),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    _PermRow(
                      name: 'RECEIVE_SMS',
                      granted: perms.receiveSms,
                      reason: 'Reads incoming SMS broadcasts locally to evaluate your rules.',
                      onTap: () => controller.requestPermission('smsReceive'),
                    ),
                    const Divider(indent: 16, endIndent: 16),
                    _PermRow(
                      name: 'SEND_SMS',
                      granted: perms.sendSms,
                      reason: 'Sends matching SMS directly through your selected SIM card.',
                      onTap: () => controller.requestPermission('smsSend'),
                    ),
                    const Divider(indent: 16, endIndent: 16),
                    _PermRow(
                      name: 'POST_NOTIFICATIONS',
                      granted: perms.notifications,
                      reason: 'Optional: failure alerts without exposing SMS body text.',
                      onTap: () => controller.requestPermission('notifications'),
                    ),
                    const Divider(indent: 16, endIndent: 16),
                    const ListTile(
                      leading: Icon(Icons.wifi_off_rounded, color: AppColors.modernGreen),
                      title: Text('INTERNET & ACCESS_NETWORK_STATE', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                      subtitle: Text('NOT declared. Network requests are physically impossible.', style: TextStyle(fontSize: 12)),
                      trailing: Text('ABSENT', style: TextStyle(color: AppColors.modernGreen, fontWeight: FontWeight.w800, fontSize: 11.5)),
                    ),
                    const Divider(indent: 16, endIndent: 16),
                    const ListTile(
                      leading: Icon(Icons.block_rounded, color: AppColors.modernGreen),
                      title: Text('Permissions Intentionally Avoided', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                      subtitle: Text(
                        'READ_CONTACTS, READ_SMS, READ_PHONE_STATE, Location, Camera, Microphone, Accessibility, Notification Listener, Overlay, Device Admin.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const SectionHeader(title: 'Local Encrypted Storage'),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.storage_rounded),
                      title: const Text('SQLite Queue & Activity DB'),
                      subtitle: const Text('Pending SMS is encrypted with Android Keystore AES-256-GCM and scrubbed once SENT.'),
                      trailing: Text(AppValidators.formatBytes(state.databaseSizeBytes), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    const Divider(indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.key_rounded),
                      title: const Text('Encrypted Preferences'),
                      subtitle: const Text('Settings, rules, destinations & salted PBKDF2 PIN hash.'),
                      trailing: Text(AppValidators.formatBytes(state.prefsSizeBytes), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    const Divider(indent: 16, endIndent: 16),
                    const ListTile(
                      leading: Icon(Icons.cloud_off_outlined),
                      title: Text('Android Cloud Backup'),
                      subtitle: Text('Disabled via allowBackup="false" and data_extraction_rules.xml.'),
                      trailing: Text('OFF', style: TextStyle(color: AppColors.modernGreen, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const SectionHeader(title: 'Honest Platform Limitations'),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'No ordinary Android app can block access to SMS messages by Android itself, the device manufacturer, the mobile carrier, or privileged/rooted system apps. Force-stopping the app halts background SMS reception until you manually reopen it.',
                    style: TextStyle(fontSize: 13, height: 1.45, color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const SectionHeader(title: 'Dependency Audit'),
              const SizedBox(height: 8),
              const Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(Icons.inventory_2_outlined, color: AppColors.modernGreen),
                      title: Text('Third-Party Dart Runtime Packages: 0'),
                      subtitle: Text('Flutter SDK (Material 3) only.'),
                    ),
                    Divider(indent: 16, endIndent: 16),
                    ListTile(
                      leading: Icon(Icons.code_rounded, color: AppColors.modernGreen),
                      title: Text('Third-Party Android SDKs: 0'),
                      subtitle: Text('Zero Play Services, Firebase, Analytics, AdMob, or Meta SDKs.'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const SectionHeader(title: 'Data Deletion Controls'),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.cleaning_services_outlined),
                      title: const Text('Run Retention Cleanup Now'),
                      subtitle: Text('Deletes completed activity older than ${controller.settings.retentionDays} days.'),
                      onTap: () async {
                        final count = await controller.runRetentionCleanup();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Removed $count expired record(s).')),
                          );
                        }
                      },
                    ),
                    const Divider(indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.history_toggle_off_rounded),
                      title: const Text('Clear Activity History'),
                      subtitle: const Text('Keeps pending queue, rules, and destinations.'),
                      onTap: () async {
                        await controller.clearActivityHistory();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Activity history cleared.')),
                          );
                        }
                      },
                    ),
                    const Divider(indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.delete_forever_rounded, color: AppColors.softRed),
                      title: const Text('Wipe All Local Data', style: TextStyle(color: AppColors.softRed, fontWeight: FontWeight.w700)),
                      subtitle: const Text('Deletes Keystore key, PIN, settings, destinations, rules, queue & history.'),
                      onTap: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Wipe all local data?'),
                            content: const Text(
                              'This permanently deletes all encrypted settings, rules, destinations, pending messages, and activity history on this device.',
                            ),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                              FilledButton(
                                style: FilledButton.styleFrom(backgroundColor: AppColors.softRed),
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Wipe Everything'),
                              ),
                            ],
                          ),
                        );
                        if (confirm == true) {
                          await controller.wipeAllData();
                          if (context.mounted) Navigator.pop(context);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PermRow extends StatelessWidget {
  const _PermRow({
    required this.name,
    required this.granted,
    required this.reason,
    required this.onTap,
  });

  final String name;
  final bool granted;
  final String reason;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(
        granted ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
        color: granted ? AppColors.modernGreen : AppColors.amber,
      ),
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
      subtitle: Text(reason, style: const TextStyle(fontSize: 12)),
      trailing: granted
          ? const Text('Granted', style: TextStyle(color: AppColors.modernGreen, fontWeight: FontWeight.w700, fontSize: 12))
          : TextButton(onPressed: onTap, child: const Text('Grant')),
    );
  }
}
