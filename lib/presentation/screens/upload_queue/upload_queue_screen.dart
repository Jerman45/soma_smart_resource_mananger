import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/providers.dart';
import '../../../domain/models/resource_draft.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';

class UploadQueueScreen extends ConsumerWidget {
  const UploadQueueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draftsAsync = ref.watch(draftsProvider);
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Upload Queue',
            subtitle:
                'Local items prepared for future upload. No upload engine is active and nothing is sent to the website in this phase.',
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Row(
              children: [
                Icon(Icons.pause_circle_outline, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Sync is not connected. Ready drafts remain local on this device until real backend upload is implemented and tested.',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: draftsAsync.when(
              data: (drafts) {
                final ready = drafts.where((d) => d.status == DraftStatus.readyForUpload).toList();
                final queued = drafts.where((d) => d.status == DraftStatus.pendingUpload || d.status == DraftStatus.failed).toList();
                if (ready.isEmpty && queued.isEmpty) {
                  return const EmptyState(
                    icon: Icons.cloud_upload_outlined,
                    title: 'No items waiting for upload',
                    message:
                        'Drafts marked "Ready for upload" will appear here as locally prepared items. No automatic upload will run.',
                  );
                }
                return ListView(
                  children: [
                    if (ready.isNotEmpty) ...[
                      Text('Ready locally (not uploaded)', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      ...ready.map((draft) => Card(
                            child: ListTile(
                              leading: Icon(Icons.check_circle_outline, color: theme.colorScheme.tertiary),
                              title: Text(draft.title),
                              subtitle: Text('${draft.status.label} • Stored locally • No upload performed'),
                            ),
                          )),
                      const SizedBox(height: 16),
                    ],
                    if (queued.isNotEmpty) ...[
                      Text('Queue history (future integration)', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      ...queued.map((draft) {
                        final isFailed = draft.status == DraftStatus.failed;
                        return Card(
                          child: ListTile(
                            leading: Icon(
                              isFailed ? Icons.error_outline : Icons.hourglass_top_outlined,
                              color: isFailed ? theme.colorScheme.error : theme.colorScheme.primary,
                            ),
                            title: Text(draft.title),
                            subtitle: Text('${draft.status.label}${draft.lastError != null ? ' • ${draft.lastError}' : ''}\nNo automatic retry is running.'),
                            isThreeLine: true,
                          ),
                        );
                      }),
                    ],
                  ],
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Failed to load queue: $e')),
            ),
          ),
        ],
      ),
    );
  }
}
