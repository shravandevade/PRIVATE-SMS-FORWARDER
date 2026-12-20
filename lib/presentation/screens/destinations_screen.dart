import 'package:flutter/material.dart';
import '../../application/app_controller.dart';
import '../../domain/models.dart';
import '../../domain/validators.dart';
import '../theme/app_theme.dart';
import '../widgets/status_widgets.dart';

class DestinationsScreen extends StatelessWidget {
  const DestinationsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final destinations = controller.state.destinations;
    final rules = controller.state.rules;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Targets'),
        actions: [
          IconButton(
            tooltip: 'Add number',
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: () => _showEditor(context, null),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'targets_fab',
        onPressed: () => _showEditor(context, null),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Target'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          if (destinations.isEmpty)
            EmptyStateCard(
              icon: Icons.contact_phone_outlined,
              title: 'No target numbers added',
              description:
                  'Add a mobile number below. Country code and number are normalized cleanly so digits are never duplicated.',
              actionLabel: 'Add Target',
              onAction: () => _showEditor(context, null),
            )
          else
            ...destinations.map((dest) {
              final linkedCount = rules.where((r) => r.enabled && r.actionType == RuleActionType.forward && r.destinationIds.contains(dest.id)).length;
              final formatted = AppValidators.formatPhoneDisplay(dest.phoneNumber, countryCode: dest.countryCode);

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            InitialAvatar(
                              label: dest.name,
                              color: dest.enabled ? AppColors.electricBlue : Colors.grey,
                              size: 46,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(dest.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 2),
                                  Text(
                                    formatted,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: dest.enabled,
                              onChanged: (v) => controller.saveDestination(dest.copyWith(enabled: v)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: (linkedCount > 0 ? AppColors.modernGreen : AppColors.amber).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                linkedCount > 0 ? '$linkedCount active rule${linkedCount == 1 ? '' : 's'}' : 'No active rule',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: linkedCount > 0 ? AppColors.modernGreen : AppColors.amber,
                                ),
                              ),
                            ),
                            const Spacer(),
                            TextButton.icon(
                              onPressed: controller.isBusy ? null : () => _sendTest(context, dest),
                              icon: const Icon(Icons.send_rounded, size: 15),
                              label: const Text('Test'),
                              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                            ),
                            TextButton.icon(
                              onPressed: () => _showEditor(context, dest),
                              icon: const Icon(Icons.edit_outlined, size: 15),
                              label: const Text('Edit'),
                              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                            ),
                            IconButton(
                              tooltip: 'Delete target',
                              icon: const Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.softRed),
                              onPressed: () => _confirmDelete(context, dest),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Future<void> _sendTest(BuildContext context, Destination dest) async {
    final messenger = ScaffoldMessenger.of(context);
    final res = await controller.testSmsMessage(
      phoneNumber: dest.phoneNumber,
      countryCode: dest.countryCode,
    );
    final ok = res['ok'] == true;
    final display = AppValidators.formatPhoneDisplay(dest.phoneNumber, countryCode: dest.countryCode);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Test SMS sent to $display (${res['partsCount']} part).'
              : 'Test SMS failed: ${res['errorReason'] ?? res['errorCode']}',
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, Destination dest) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete target?'),
        content: Text('Remove "${dest.name}" and unlink it from forwarding rules?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.softRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) await controller.deleteDestination(dest.id);
  }

  Future<void> _showEditor(BuildContext context, Destination? existing) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _DestinationEditorSheet(controller: controller, existing: existing),
    );
  }
}

class _DestinationEditorSheet extends StatefulWidget {
  const _DestinationEditorSheet({required this.controller, this.existing});

  final AppController controller;
  final Destination? existing;

  @override
  State<_DestinationEditorSheet> createState() => _DestinationEditorSheetState();
}

class _DestinationEditorSheetState extends State<_DestinationEditorSheet> {
  static const _commonCodes = ['+91', '+1', '+44', '+61', '+971', '+65'];

  late final TextEditingController _name;
  late final TextEditingController _cc;
  late final TextEditingController _phone;
  late String _profileId;
  late bool _autoLinkAllSms;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final initialCc = (e?.countryCode.trim().isNotEmpty == true) ? e!.countryCode.trim() : '+91';
    // CRITICAL FIX: strip country code when populating Mobile Number field so it NEVER appears twice.
    final initialLocal = e != null ? AppValidators.extractLocalNumber(e.phoneNumber, initialCc) : '';

    _name = TextEditingController(text: e?.name ?? '');
    _cc = TextEditingController(text: initialCc);
    _phone = TextEditingController(text: initialLocal);
    _profileId = e?.profileId ?? widget.controller.settings.activeProfileId;

    final hasActiveLinkedRule = widget.controller.state.rules.any(
      (r) => r.enabled && r.actionType == RuleActionType.forward && r.destinationIds.isNotEmpty,
    );
    _autoLinkAllSms = e == null && !hasActiveLinkedRule;
  }

  @override
  void dispose() {
    _name.dispose();
    _cc.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _onPhoneChanged(String raw) {
    final cleaned = raw.trim();
    final ccDigits = _cc.text.replaceAll(RegExp(r'\D'), '');
    // If user pasted a full "+919876543210", automatically split it cleanly.
    if (cleaned.startsWith('+') && ccDigits.isNotEmpty) {
      final digits = cleaned.substring(1).replaceAll(RegExp(r'\D'), '');
      if (digits.startsWith(ccDigits) && digits.length > ccDigits.length + 6) {
        final local = digits.substring(ccDigits.length);
        _phone.value = TextEditingValue(
          text: local,
          selection: TextSelection.collapsed(offset: local.length),
        );
      }
    }
    setState(() => _error = null);
  }

  String? get _previewE164 => AppValidators.normalizeE164(_phone.text.trim(), countryCode: _cc.text.trim());

  Future<void> _save() async {
    final name = _name.text.trim();
    final cc = _cc.text.trim().startsWith('+') ? _cc.text.trim() : '+${_cc.text.replaceAll(RegExp(r'\D'), '')}';
    final normalized = AppValidators.normalizeE164(_phone.text.trim(), countryCode: cc);
    if (name.isEmpty) {
      setState(() => _error = 'Enter a friendly name.');
      return;
    }
    if (normalized == null) {
      setState(() => _error = 'Enter a valid mobile number (7–15 digits total with country code).');
      return;
    }

    await widget.controller.saveDestination(
      Destination(
        id: widget.existing?.id ?? '',
        name: name,
        countryCode: cc,
        phoneNumber: normalized,
        enabled: widget.existing?.enabled ?? true,
        profileId: _profileId,
      ),
    );

    if (_autoLinkAllSms) {
      final savedDest = widget.controller.state.destinations
          .where((d) => d.phoneNumber == normalized && d.name == name)
          .lastOrNull;
      if (savedDest != null) {
        final existingAllRule = widget.controller.state.rules
            .where((r) => r.id == 'rule_forward_all')
            .firstOrNull;
        if (existingAllRule != null) {
          final updatedIds = {...existingAllRule.destinationIds, savedDest.id}.toList();
          await widget.controller.saveRule(existingAllRule.copyWith(enabled: true, destinationIds: updatedIds));
        } else {
          await widget.controller.saveRule(
            ForwardingRule(
              id: 'rule_forward_all',
              name: 'Forward All SMS',
              priority: 50,
              enabled: true,
              profileId: 'all',
              senderCategory: SenderCategory.any,
              actionType: RuleActionType.forward,
              destinationIds: [savedDest.id],
            ),
          );
        }
      }
    }

    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final profiles = widget.controller.state.profiles;
    final preview = _previewE164;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.of(context).viewInsets.bottom + 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.existing == null ? 'Add Target Number' : 'Edit Target Number',
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -0.4),
            ),
            const SizedBox(height: 4),
            Text(
              'Enter the country code once, and only the local digits in Mobile number.',
              style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Label (e.g. Backup Phone)',
                prefixIcon: Icon(Icons.label_outline_rounded),
              ),
            ),
            const SizedBox(height: 12),
            // Quick country code pills
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _commonCodes.map((code) {
                  final selected = _cc.text.trim() == code;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(code),
                      selected: selected,
                      onSelected: (_) => setState(() => _cc.text = code),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                SizedBox(
                  width: 92,
                  child: TextField(
                    controller: _cc,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Code', hintText: '+91'),
                    onChanged: (_) => setState(() => _error = null),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Mobile number (local)',
                      hintText: '9876543210',
                    ),
                    onChanged: _onPhoneChanged,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // Live normalized E.164 preview banner
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: (preview != null ? AppColors.modernGreen : Theme.of(context).colorScheme.surfaceContainerHighest)
                    .withValues(alpha: preview != null ? 0.12 : 0.7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: preview != null ? AppColors.modernGreen.withValues(alpha: 0.35) : Colors.transparent,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    preview != null ? Icons.check_circle_rounded : Icons.phone_outlined,
                    size: 16,
                    color: preview != null ? AppColors.modernGreen : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      preview != null
                          ? 'Will forward to: ${AppValidators.formatPhoneDisplay(preview, countryCode: _cc.text.trim())}'
                          : 'Enter mobile digits to preview final number',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: preview != null ? AppColors.modernGreen : Theme.of(context).colorScheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (profiles.isNotEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: profiles.any((p) => p.id == _profileId) ? _profileId : profiles.first.id,
                decoration: const InputDecoration(labelText: 'Profile'),
                items: profiles.map((p) => DropdownMenuItem(value: p.id, child: Text(p.name))).toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _profileId = v);
                },
              ),
            ],
            if (widget.existing == null) ...[
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Forward all incoming SMS here', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                subtitle: const Text('Automatically links an active "Forward All SMS" rule so it works right away.', style: TextStyle(fontSize: 11.5)),
                value: _autoLinkAllSms,
                onChanged: (v) => setState(() => _autoLinkAllSms = v),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(_error!, style: const TextStyle(color: AppColors.softRed, fontSize: 12.5, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: _save, child: const Text('Save Target'))),
          ],
        ),
      ),
    );
  }
}
