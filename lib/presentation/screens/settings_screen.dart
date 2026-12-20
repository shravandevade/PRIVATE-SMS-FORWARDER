import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../application/app_controller.dart';
import '../../domain/models.dart';
import '../../domain/validators.dart';
import '../theme/app_theme.dart';
import '../widgets/status_widgets.dart';
import 'privacy_center_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _prefix = TextEditingController();
  bool _syncedPrefix = false;

  @override
  void dispose() {
    _prefix.dispose();
    super.dispose();
  }

  Future<void> _configurePin() async {
    final ctrl = TextEditingController();
    final pin = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set App Lock PIN'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          obscureText: true,
          maxLength: 8,
          decoration: const InputDecoration(labelText: '4–8 digit PIN'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    ctrl.dispose();
    if (pin == null || pin.isEmpty) return;
    final ok = await widget.controller.setPin(pin);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ok ? 'PIN lock enabled (PBKDF2-HMAC-SHA256).' : 'PIN must be 4–8 digits.')),
      );
    }
  }

  Future<void> _showProfileEditor([ForwardingProfile? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'New Profile' : 'Edit Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Profile name')),
            const SizedBox(height: 10),
            TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description (optional)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (saved == true && nameCtrl.text.trim().isNotEmpty) {
      await widget.controller.saveProfile(
        ForwardingProfile(
          id: existing?.id ?? '',
          name: nameCtrl.text.trim(),
          description: descCtrl.text.trim(),
          enabled: existing?.enabled ?? true,
        ),
      );
    }
    nameCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _exportBackup() async {
    final json = await widget.controller.exportConfig();
    await Clipboard.setData(ClipboardData(text: json));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Backup JSON copied to clipboard.')),
      );
    }
  }

  Future<void> _importBackup() async {
    final ctrl = TextEditingController();
    final raw = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import Configuration JSON'),
        content: TextField(controller: ctrl, maxLines: 8, decoration: const InputDecoration(hintText: 'Paste exported JSON backup...')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Import')),
        ],
      ),
    );
    ctrl.dispose();
    if (raw == null || raw.isEmpty) return;
    try {
      final summary = await widget.controller.importConfig(raw);
      _syncedPrefix = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imported ${summary['destinationsCount']} target(s) & ${summary['rulesCount']} rule(s).')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invalid backup JSON.')));
      }
    }
  }

  Future<void> _pickQuietTime(bool isStart) async {
    final s = widget.controller.settings;
    final current = isStart ? s.quietHoursStartMinutes : s.quietHoursEndMinutes;
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60));
    if (picked == null) return;
    final mins = picked.hour * 60 + picked.minute;
    await widget.controller.saveSettings(
      isStart ? s.copyWith(quietHoursStartMinutes: mins) : s.copyWith(quietHoursEndMinutes: mins),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.controller.state;
    final s = state.settings;
    if (!_syncedPrefix) {
      _prefix.text = s.customPrefix;
      _syncedPrefix = true;
    }

    final simValue = s.defaultSimMode == 'sub_id' && state.observedSims.contains(s.defaultSimSubId)
        ? 'sub_${s.defaultSimSubId}'
        : (s.defaultSimMode == 'default' ? 'default' : 'same_as_received');

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Card(
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: AppColors.modernGreen.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.shield_outlined, color: AppColors.modernGreen),
              ),
              title: const Text('Privacy Center', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Offline audit, permissions, storage & wipe controls'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => PrivacyCenterScreen(controller: widget.controller)),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(title: 'Dual SIM'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: DropdownButtonFormField<String>(
                key: ValueKey(simValue),
                initialValue: simValue,
                decoration: const InputDecoration(labelText: 'Sending SIM (no READ_PHONE_STATE needed)'),
                items: [
                  const DropdownMenuItem(value: 'same_as_received', child: Text('Same SIM as received SMS')),
                  const DropdownMenuItem(value: 'default', child: Text('Android default SMS SIM')),
                  ...state.observedSims.map((id) => DropdownMenuItem(value: 'sub_$id', child: Text('Observed SIM (subId $id)'))),
                ],
                onChanged: (val) {
                  if (val == null) return;
                  if (val.startsWith('sub_')) {
                    final id = int.tryParse(val.substring(4)) ?? -1;
                    widget.controller.saveSettings(s.copyWith(defaultSimMode: 'sub_id', defaultSimSubId: id));
                  } else {
                    widget.controller.saveSettings(s.copyWith(defaultSimMode: val));
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(title: 'Message Format'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _prefix,
                    decoration: const InputDecoration(labelText: 'Message prefix'),
                    onChanged: (val) => widget.controller.saveSettings(s.copyWith(customPrefix: val)),
                  ),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Include sender'), value: s.includeSender, onChanged: (v) => widget.controller.saveSettings(s.copyWith(includeSender: v))),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Include date & time'), value: s.includeDateTime, onChanged: (v) => widget.controller.saveSettings(s.copyWith(includeDateTime: v))),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Include SMS content'), value: s.includeContent, onChanged: (v) => widget.controller.saveSettings(s.copyWith(includeContent: v))),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColors.indigoVivid.withValues(alpha: 0.10),
                          AppColors.electricBlue.withValues(alpha: 0.06),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.electricBlue.withValues(alpha: 0.22)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.sms_outlined, size: 14, color: AppColors.electricBlue),
                            SizedBox(width: 6),
                            Text('LIVE SMS PREVIEW', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: AppColors.electricBlue)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(AppValidators.formatMessagePreview(s), style: const TextStyle(fontSize: 12.5, height: 1.4)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(title: 'Quiet Hours, Retry & Retention'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Quiet Hours'),
                    subtitle: Text('${AppValidators.formatMinutesOfDay(s.quietHoursStartMinutes)} – ${AppValidators.formatMinutesOfDay(s.quietHoursEndMinutes)}'),
                    value: s.quietHoursEnabled,
                    onChanged: (v) => widget.controller.saveSettings(s.copyWith(quietHoursEnabled: v)),
                  ),
                  if (s.quietHoursEnabled) ...[
                    Row(
                      children: [
                        Expanded(child: OutlinedButton(onPressed: () => _pickQuietTime(true), child: Text('Start ${AppValidators.formatMinutesOfDay(s.quietHoursStartMinutes)}'))),
                        const SizedBox(width: 8),
                        Expanded(child: OutlinedButton(onPressed: () => _pickQuietTime(false), child: Text('End ${AppValidators.formatMinutesOfDay(s.quietHoursEndMinutes)}'))),
                      ],
                    ),
                    SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Allow OTP during quiet hours'), value: s.quietHoursAllowOtp, onChanged: (v) => widget.controller.saveSettings(s.copyWith(quietHoursAllowOtp: v))),
                  ],
                  const Divider(),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Max Retry Attempts'),
                    trailing: DropdownButton<int>(
                      value: s.maxRetries,
                      items: [2, 3, 5, 8, 10].map((n) => DropdownMenuItem(value: n, child: Text('$n'))).toList(),
                      onChanged: (v) {
                        if (v != null) widget.controller.saveSettings(s.copyWith(maxRetries: v));
                      },
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Initial Retry Backoff'),
                    trailing: DropdownButton<int>(
                      value: [15, 30, 60, 120, 300].contains(s.initialBackoffSeconds) ? s.initialBackoffSeconds : 30,
                      items: [15, 30, 60, 120, 300].map((n) => DropdownMenuItem(value: n, child: Text('${n}s'))).toList(),
                      onChanged: (v) {
                        if (v != null) widget.controller.saveSettings(s.copyWith(initialBackoffSeconds: v));
                      },
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Duplicate Window'),
                    trailing: DropdownButton<int>(
                      value: s.duplicateWindowSeconds,
                      items: [30, 60, 120, 300, 600].map((n) => DropdownMenuItem(value: n, child: Text('${n}s'))).toList(),
                      onChanged: (v) {
                        if (v != null) widget.controller.saveSettings(s.copyWith(duplicateWindowSeconds: v));
                      },
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Retention Period'),
                    trailing: DropdownButton<int>(
                      value: s.retentionDays,
                      items: [1, 7, 14, 30, 90].map((n) => DropdownMenuItem(value: n, child: Text('$n days'))).toList(),
                      onChanged: (v) {
                        if (v != null) widget.controller.saveSettings(s.copyWith(retentionDays: v));
                      },
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Retain SMS preview after sending'),
                    subtitle: const Text('OFF by default for maximum privacy.'),
                    value: s.storeCompletedContent,
                    onChanged: (v) => widget.controller.saveSettings(s.copyWith(storeCompletedContent: v)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          SectionHeader(title: 'Forwarding Profiles', actionLabel: 'Add Profile', onAction: () => _showProfileEditor()),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                for (int i = 0; i < state.profiles.length; i++) ...[
                  if (i > 0) const Divider(indent: 16, endIndent: 16),
                  ListTile(
                    leading: Icon(
                      s.activeProfileId == state.profiles[i].id ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                      color: s.activeProfileId == state.profiles[i].id ? Theme.of(context).colorScheme.primary : null,
                    ),
                    title: Text(state.profiles[i].name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: state.profiles[i].description.isNotEmpty
                        ? Text(state.profiles[i].description, style: const TextStyle(fontSize: 12))
                        : null,
                    onTap: () => widget.controller.saveSettings(s.copyWith(activeProfileId: state.profiles[i].id)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(icon: const Icon(Icons.edit_outlined, size: 18), onPressed: () => _showProfileEditor(state.profiles[i])),
                        if (state.profiles.length > 1)
                          IconButton(icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.softRed), onPressed: () => widget.controller.deleteProfile(state.profiles[i].id)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(title: 'Appearance & Notifications'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'system', label: Text('System')),
                      ButtonSegment(value: 'light', label: Text('Light')),
                      ButtonSegment(value: 'dark', label: Text('Dark')),
                    ],
                    selected: {s.themeMode},
                    onSelectionChanged: (sel) => widget.controller.saveSettings(s.copyWith(themeMode: sel.first)),
                  ),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Android 12+ Dynamic Color'), value: s.useDynamicColor, onChanged: (v) => widget.controller.saveSettings(s.copyWith(useDynamicColor: v))),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Notifications'),
                    value: s.notificationsEnabled,
                    onChanged: (v) async {
                      if (v && !state.permissions.notifications) await widget.controller.requestPermission('notifications');
                      await widget.controller.saveSettings(s.copyWith(notificationsEnabled: v));
                    },
                  ),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Notify on failure'), value: s.notifyOnFailure, onChanged: (v) => widget.controller.saveSettings(s.copyWith(notifyOnFailure: v))),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Notify on success'), value: s.notifyOnSuccess, onChanged: (v) => widget.controller.saveSettings(s.copyWith(notifyOnSuccess: v))),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(title: 'Security & Backup'),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('PIN App Lock'),
                  subtitle: Text(state.hasPin ? 'PBKDF2-HMAC-SHA256 + FLAG_SECURE enabled' : 'Protect forwarding rules & targets'),
                  value: s.appLockEnabled && state.hasPin,
                  onChanged: (v) async {
                    if (v) {
                      await _configurePin();
                    } else {
                      await widget.controller.clearPin();
                    }
                  },
                ),
                if (state.hasPin && state.permissions.biometricAvailable)
                  SwitchListTile(title: const Text('Unlock with Biometrics'), value: s.biometricEnabled, onChanged: (v) => widget.controller.saveSettings(s.copyWith(biometricEnabled: v))),
                const Divider(indent: 16, endIndent: 16),
                ListTile(leading: const Icon(Icons.upload_outlined), title: const Text('Export Backup JSON'), subtitle: const Text('Copies config to clipboard'), onTap: _exportBackup),
                ListTile(leading: const Icon(Icons.download_outlined), title: const Text('Import Backup JSON'), subtitle: const Text('Restores profiles, rules & targets'), onTap: _importBackup),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(title: 'Background Reliability'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        state.isIgnoringBatteryOptimizations ? Icons.battery_charging_full_rounded : Icons.battery_alert_rounded,
                        color: state.isIgnoringBatteryOptimizations ? AppColors.modernGreen : AppColors.amber,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          state.isIgnoringBatteryOptimizations
                              ? 'Battery optimization: Unrestricted'
                              : 'Battery optimization active (${state.deviceManufacturer})',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppValidators.manufacturerBatteryGuidance(state.deviceManufacturer),
                    style: TextStyle(fontSize: 12.5, height: 1.4, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: OutlinedButton(onPressed: widget.controller.openBatteryOptimizationSettings, child: const Text('Battery Settings'))),
                      const SizedBox(width: 10),
                      Expanded(child: OutlinedButton(onPressed: widget.controller.openAppSettings, child: const Text('App Info'))),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
