import 'package:flutter/material.dart';
import '../../application/app_controller.dart';
import '../../domain/models.dart';
import '../../domain/validators.dart';
import '../theme/app_theme.dart';
import '../widgets/status_widgets.dart';

class ActivityQueueScreen extends StatefulWidget {
  const ActivityQueueScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<ActivityQueueScreen> createState() => _ActivityQueueScreenState();
}

class _ActivityQueueScreenState extends State<ActivityQueueScreen> {
  int _segment = 0;

  @override
  Widget build(BuildContext context) {
    final activities = widget.controller.state.activities;
    final queue = widget.controller.state.queue;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Activity & Queue'),
        actions: [
          if (_segment == 1 && queue.isNotEmpty)
            IconButton(
              tooltip: 'Retry all due SMS',
              icon: const Icon(Icons.replay_rounded),
              onPressed: widget.controller.isBusy ? null : widget.controller.retryAllQueue,
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                segments: [
                  ButtonSegment(value: 0, label: Text('History (${activities.length})'), icon: const Icon(Icons.history_rounded)),
                  ButtonSegment(value: 1, label: Text('Queue (${queue.length})'), icon: const Icon(Icons.schedule_rounded)),
                ],
                selected: {_segment},
                onSelectionChanged: (s) => setState(() => _segment = s.first),
              ),
            ),
          ),
          Expanded(
            child: _segment == 0 ? _buildHistory(context, activities) : _buildQueue(context, queue),
          ),
        ],
      ),
    );
  }

  Widget _buildHistory(BuildContext context, List<ActivityRecord> activities) {
    if (activities.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          EmptyStateCard(
            icon: Icons.history_rounded,
            title: 'No activity recorded',
            description: 'Original SMS content is NOT kept after forwarding completes by default — only status metadata.',
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
      itemCount: activities.length,
      itemBuilder: (context, idx) {
        final rec = activities[idx];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(rec.status.label),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(AppValidators.statusExplanation(rec.status)),
                      const SizedBox(height: 10),
                      Text('Sender: ${rec.sender}'),
                      Text('Target: ${rec.destinationLabel} (${rec.destinationPhone})'),
                      Text('Rule: ${rec.ruleName}'),
                      Text('Time: ${AppValidators.formatTimestamp(rec.timestampMs)}'),
                      if (rec.failureReason.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text('Reason: ${rec.failureReason} (${rec.failureCode})', style: const TextStyle(color: AppColors.softRed)),
                      ],
                      if (rec.contentPreview.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text('Preview: ${rec.contentPreview}'),
                      ],
                    ],
                  ),
                  actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(rec.sender, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14), overflow: TextOverflow.ellipsis),
                        ),
                        StatusPill(status: rec.status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('${rec.destinationLabel} • ${rec.ruleName}', style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 2),
                    Text(AppValidators.formatTimestamp(rec.timestampMs), style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    if (rec.failureReason.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        rec.failureReason,
                        style: TextStyle(
                          fontSize: 12,
                          color: rec.status == ForwardingStatus.suppressed
                              ? Theme.of(context).colorScheme.onSurfaceVariant
                              : AppColors.softRed,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildQueue(BuildContext context, List<QueueItem> queue) {
    if (queue.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          EmptyStateCard(
            icon: Icons.check_circle_outline_rounded,
            title: 'Queue is empty',
            description: 'If cellular service is unavailable, SMS jobs are encrypted locally and retried automatically via JobScheduler.',
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
      itemCount: queue.length,
      itemBuilder: (context, idx) {
        final item = queue[idx];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(item.sender, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
                      StatusPill(status: item.status),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('To ${item.destinationLabel} (${item.destinationPhone})', style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 4),
                  Text(
                    'Attempts: ${item.retryCount}/${item.maxRetries}'
                    '${item.lastAttemptMs > 0 ? " • Last: ${AppValidators.formatRelativeTime(item.lastAttemptMs)}" : ""}'
                    '${item.nextRetryMs > 0 ? " • Next: ${AppValidators.formatRelativeTime(item.nextRetryMs)}" : ""}',
                    style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                  if (item.failureReason.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(item.failureReason, style: const TextStyle(color: AppColors.softRed, fontSize: 12)),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (item.hasContent)
                        TextButton.icon(
                          onPressed: () => widget.controller.retryQueueItem(item.id),
                          icon: const Icon(Icons.replay_rounded, size: 16),
                          label: const Text('Retry Now'),
                        )
                      else
                        Text('Content scrubbed', style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Delete pending job',
                        icon: const Icon(Icons.delete_outline_rounded, color: AppColors.softRed),
                        onPressed: () => widget.controller.deleteQueueItem(item.id),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
