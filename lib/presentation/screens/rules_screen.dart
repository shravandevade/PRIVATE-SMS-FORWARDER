import 'package:flutter/material.dart';
import '../../application/app_controller.dart';
import '../../domain/models.dart';
import '../../domain/validators.dart';
import '../theme/app_theme.dart';
import '../widgets/status_widgets.dart';

class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final rules = controller.state.rules;
    final destById = {for (final d in controller.state.destinations) d.id: d};

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rules'),
        actions: [
          IconButton(
            tooltip: 'Rule Simulator',
            icon: const Icon(Icons.science_outlined),
            onPressed: () => showRuleSimulatorSheet(context, controller),
          ),
          IconButton(
            tooltip: 'Add rule',
            icon: const Icon(Icons.add_rounded),
            onPressed: () => _showRuleEditor(context, null),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'rules_fab',
        onPressed: () => _showRuleEditor(context, null),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Rule'),
      ),
      body: rules.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: EmptyStateCard(
                icon: Icons.rule_rounded,
                title: 'No rules configured',
                description: 'Create rules to forward OTP, banking, or delivery SMS locally — and block promotional spam.',
                actionLabel: 'Create Rule',
                onAction: () => _showRuleEditor(context, null),
              ),
            )
          : ReorderableListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemCount: rules.length,
              onReorderItem: controller.reorderRules,
              itemBuilder: (context, index) {
                final rule = rules[index];
                final isBlock = rule.actionType == RuleActionType.block;
                final linkedDestNames = rule.destinationIds
                    .map((id) => destById[id]?.name)
                    .whereType<String>()
                    .toList();

                return Padding(
                  key: ValueKey(rule.id),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => _showRuleEditor(context, rule),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                ReorderableDragStartListener(
                                  index: index,
                                  child: Icon(Icons.drag_indicator_rounded, color: Theme.of(context).colorScheme.onSurfaceVariant),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: (isBlock ? AppColors.softRed : AppColors.indigoVivid).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '#${index + 1} ${isBlock ? 'BLOCK' : 'FORWARD'}',
                                    style: TextStyle(
                                      color: isBlock ? AppColors.softRed : AppColors.indigoVivid,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (rule.senderCategory != SenderCategory.any)
                                  Text(
                                    rule.senderCategory.label,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                const Spacer(),
                                Switch(
                                  value: rule.enabled,
                                  onChanged: (v) => controller.saveRule(rule.copyWith(enabled: v)),
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.only(left: 30),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(rule.name, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 4),
                                  Text(
                                    _ruleSummary(rule, linkedDestNames),
                                    style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  String _ruleSummary(ForwardingRule rule, List<String> destNames) {
    final parts = <String>[];
    if (rule.senderFilter.isNotEmpty) parts.add('Sender: ${rule.senderFilter}');
    if (rule.includeKeywords.isNotEmpty) parts.add('Include: ${rule.includeKeywords.join(", ")}');
    if (rule.excludeKeywords.isNotEmpty) parts.add('Exclude: ${rule.excludeKeywords.join(", ")}');
    if (rule.actionType == RuleActionType.forward) {
      parts.add(destNames.isEmpty ? 'No target linked yet' : 'To: ${destNames.join(", ")}');
    }
    if (rule.scheduleEnabled) {
      parts.add('${AppValidators.formatMinutesOfDay(rule.scheduleStartMinutes)}–${AppValidators.formatMinutesOfDay(rule.scheduleEndMinutes)}');
    }
    return parts.isEmpty ? 'Matches category ${rule.senderCategory.label}' : parts.join(' • ');
  }

  Future<void> _showRuleEditor(BuildContext context, ForwardingRule? existing) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _RuleEditorSheet(controller: controller, existing: existing),
    );
  }
}

class _RuleEditorSheet extends StatefulWidget {
  const _RuleEditorSheet({required this.controller, this.existing});

  final AppController controller;
  final ForwardingRule? existing;

  @override
  State<_RuleEditorSheet> createState() => _RuleEditorSheetState();
}

class _RuleEditorSheetState extends State<_RuleEditorSheet> {
  late final TextEditingController _name;
  late final TextEditingController _senderFilter;
  late final TextEditingController _includeKw;
  late final TextEditingController _excludeKw;
  late final TextEditingController _customFormat;
  late SenderCategory _category;
  late RuleActionType _action;
  late bool _caseSensitive;
  late bool _scheduleEnabled;
  late int _startMin;
  late int _endMin;
  late String _profileId;
  late Set<String> _destIds;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _senderFilter = TextEditingController(text: e?.senderFilter ?? '');
    _includeKw = TextEditingController(text: e?.includeKeywords.join(', ') ?? '');
    _excludeKw = TextEditingController(text: e?.excludeKeywords.join(', ') ?? '');
    _customFormat = TextEditingController(text: e?.customFormatTemplate ?? '');
    _category = e?.senderCategory ?? SenderCategory.any;
    _action = e?.actionType ?? RuleActionType.forward;
    _caseSensitive = e?.caseSensitive ?? false;
    _scheduleEnabled = e?.scheduleEnabled ?? false;
    _startMin = e?.scheduleStartMinutes ?? 9 * 60;
    _endMin = e?.scheduleEndMinutes ?? 18 * 60;
    _profileId = e?.profileId ?? 'all';
    _destIds = Set<String>.from(e?.destinationIds ?? []);
  }

  @override
  void dispose() {
    _name.dispose();
    _senderFilter.dispose();
    _includeKw.dispose();
    _excludeKw.dispose();
    _customFormat.dispose();
    super.dispose();
  }

  List<String> _splitCsv(String raw) =>
      raw.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    await widget.controller.saveRule(
      ForwardingRule(
        id: widget.existing?.id ?? '',
        name: name,
        priority: widget.existing?.priority ?? (widget.controller.state.rules.length + 1) * 10,
        enabled: widget.existing?.enabled ?? true,
        profileId: _profileId,
        senderFilter: _senderFilter.text.trim(),
        senderCategory: _category,
        includeKeywords: _splitCsv(_includeKw.text),
        excludeKeywords: _splitCsv(_excludeKw.text),
        caseSensitive: _caseSensitive,
        actionType: _action,
        destinationIds: _destIds.toList(),
        customFormatTemplate: _customFormat.text.trim(),
        scheduleEnabled: _scheduleEnabled,
        scheduleStartMinutes: _startMin,
        scheduleEndMinutes: _endMin,
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickTime(bool isStart) async {
    final current = isStart ? _startMin : _endMin;
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60));
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startMin = picked.hour * 60 + picked.minute;
      } else {
        _endMin = picked.hour * 60 + picked.minute;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final destinations = widget.controller.state.destinations;
    final profiles = widget.controller.state.profiles;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.of(context).viewInsets.bottom + 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(widget.existing == null ? 'New Rule' : 'Edit Rule', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const Spacer(),
                if (widget.existing != null)
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: AppColors.softRed),
                    onPressed: () async {
                      await widget.controller.deleteRule(widget.existing!.id);
                      if (context.mounted) Navigator.pop(context);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(controller: _name, decoration: const InputDecoration(labelText: 'Rule name')),
            const SizedBox(height: 12),
            SegmentedButton<RuleActionType>(
              segments: const [
                ButtonSegment(value: RuleActionType.forward, label: Text('Forward')),
                ButtonSegment(value: RuleActionType.block, label: Text('Block')),
              ],
              selected: {_action},
              onSelectionChanged: (s) => setState(() => _action = s.first),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<SenderCategory>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Smart local category'),
              items: SenderCategory.values.map((c) => DropdownMenuItem(value: c, child: Text(c.label))).toList(),
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _profileId == 'all' || profiles.any((p) => p.id == _profileId) ? _profileId : 'all',
              decoration: const InputDecoration(labelText: 'Applies to profile'),
              items: [
                const DropdownMenuItem(value: 'all', child: Text('All profiles')),
                ...profiles.map((p) => DropdownMenuItem(value: p.id, child: Text(p.name))),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _profileId = v);
              },
            ),
            const SizedBox(height: 12),
            TextField(controller: _senderFilter, decoration: const InputDecoration(labelText: 'Sender filter (comma-separated, supports *)', hintText: '*BANK*, +9198*')),
            const SizedBox(height: 12),
            TextField(controller: _includeKw, decoration: const InputDecoration(labelText: 'Include keywords (comma-separated)', hintText: 'OTP, debited, delivered')),
            const SizedBox(height: 12),
            TextField(controller: _excludeKw, decoration: const InputDecoration(labelText: 'Exclude keywords (comma-separated)', hintText: 'unsubscribe, discount')),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Case-sensitive matching'),
              value: _caseSensitive,
              onChanged: (v) => setState(() => _caseSensitive = v),
            ),
            if (_action == RuleActionType.forward) ...[
              const Text('Target Numbers', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 6),
              if (destinations.isEmpty)
                const Text('No targets yet. Add one in the Targets tab first.', style: TextStyle(fontSize: 12, color: AppColors.amber))
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: destinations.map((d) {
                    return FilterChip(
                      selected: _destIds.contains(d.id),
                      label: Text(d.name),
                      onSelected: (v) => setState(() {
                        if (v) {
                          _destIds.add(d.id);
                        } else {
                          _destIds.remove(d.id);
                        }
                      }),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: _customFormat,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Custom format template (optional)', hintText: '{prefix}\nFrom: {sender}\n{date} {time}\n{message}'),
              ),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Schedule active window'),
              value: _scheduleEnabled,
              onChanged: (v) => setState(() => _scheduleEnabled = v),
            ),
            if (_scheduleEnabled)
              Row(
                children: [
                  Expanded(child: OutlinedButton(onPressed: () => _pickTime(true), child: Text('From ${AppValidators.formatMinutesOfDay(_startMin)}'))),
                  const SizedBox(width: 10),
                  Expanded(child: OutlinedButton(onPressed: () => _pickTime(false), child: Text('To ${AppValidators.formatMinutesOfDay(_endMin)}'))),
                ],
              ),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: _save, child: const Text('Save Rule'))),
          ],
        ),
      ),
    );
  }
}

Future<void> showRuleSimulatorSheet(BuildContext context, AppController controller) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _RuleSimulatorSheet(controller: controller),
  );
}

class _RuleSimulatorSheet extends StatefulWidget {
  const _RuleSimulatorSheet({required this.controller});

  final AppController controller;

  @override
  State<_RuleSimulatorSheet> createState() => _RuleSimulatorSheetState();
}

class _RuleSimulatorSheetState extends State<_RuleSimulatorSheet> {
  final _sender = TextEditingController(text: 'VM-HDFCBK');
  final _body = TextEditingController(text: 'Your A/C XX1234 is debited by INR 2,500.00 via UPI. OTP 482910.');
  SimulationResult? _result;
  bool _running = false;

  @override
  void dispose() {
    _sender.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    setState(() => _running = true);
    final res = await widget.controller.simulateRule(sender: _sender.text.trim(), body: _body.text.trim());
    if (!mounted) return;
    setState(() {
      _result = res;
      _running = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.of(context).viewInsets.bottom + 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Local Rule Simulator', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('Runs the exact on-device Kotlin rule engine without sending SMS.', style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 14),
            TextField(controller: _sender, decoration: const InputDecoration(labelText: 'Simulated sender')),
            const SizedBox(height: 10),
            TextField(controller: _body, maxLines: 3, decoration: const InputDecoration(labelText: 'Simulated SMS body')),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(onPressed: _running ? null : _run, icon: const Icon(Icons.play_arrow_rounded), label: const Text('Test Matching')),
            ),
            if (_result != null) ...[
              const SizedBox(height: 16),
              if (_result!.detectedCategories.isNotEmpty)
                Wrap(spacing: 6, children: _result!.detectedCategories.map((c) => Chip(label: Text('Detected: ${c.toUpperCase()}'))).toList()),
              const SizedBox(height: 8),
              if (_result!.blockedByRuleName != null)
                Card(
                  color: AppColors.softRed.withValues(alpha: 0.1),
                  child: ListTile(
                    leading: const Icon(Icons.block_rounded, color: AppColors.softRed),
                    title: Text('Blocked by "${_result!.blockedByRuleName}"'),
                    subtitle: const Text('This SMS would NOT be forwarded.'),
                  ),
                )
              else if (_result!.matches.isEmpty)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.info_outline_rounded),
                    title: const Text('No target matched'),
                    subtitle: Text(_result!.suppressedReason ?? 'Enable a rule and link a target number.'),
                  ),
                )
              else
                ..._result!.matches.map((m) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${m.destinationName} (${m.ruleName})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(10)),
                                child: Text(m.formattedMessage, style: const TextStyle(fontSize: 12)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )),
            ],
          ],
        ),
      ),
    );
  }
}
