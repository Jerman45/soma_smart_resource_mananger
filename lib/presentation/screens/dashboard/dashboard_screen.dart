import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../application/providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../../domain/models/resource_draft.dart';
import '../../../domain/models/sync_status.dart';
import '../../widgets/section_header.dart';
import '../../widgets/stat_card.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draftsAsync = ref.watch(draftsProvider);
    final syncStatus = ref.watch(syncStatusProvider);
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SectionHeader(
          title: 'Dashboard',
          subtitle:
              'Overview of local resource preparation. Backend statistics appear only when verified data is connected.',
        ),
        const SizedBox(height: 16),
        _BackendNotice(syncStatus: syncStatus),
        const SizedBox(height: 20),
        draftsAsync.when(
          data: (drafts) {
            final pending = drafts.where((d) => d.status == DraftStatus.pendingUpload || d.status == DraftStatus.failed).length;
            final localDrafts = drafts.where((d) => d.status.isLocalDraft).length;
            final ready = drafts.where((d) => d.status == DraftStatus.readyForUpload).length;
            return LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final crossAxisCount = width >= 1200
                    ? 4
                    : width >= 760
                        ? 2
                        : 1;
                final cards = [
                  StatCard(
                    title: 'Local resources',
                    value: '${drafts.length}',
                    icon: Icons.folder_outlined,
                    subtitle: 'Locally stored drafts/records on this device',
                  ),
                  const StatCard(
                    title: 'Published resources',
                    value: '—',
                    icon: Icons.public_outlined,
                    subtitle: 'Unavailable (backend not connected)',
                  ),
                  const StatCard(
                    title: 'Unpublished resources',
                    value: '—',
                    icon: Icons.public_off_outlined,
                    subtitle: 'Unavailable (backend not connected)',
                  ),
                  StatCard(
                    title: 'Offline drafts',
                    value: '$localDrafts',
                    icon: Icons.edit_note_outlined,
                    subtitle: 'Saved locally, not uploaded ($ready ready for upload)',
                  ),
                  StatCard(
                    title: 'Pending uploads',
                    value: '$pending',
                    icon: Icons.cloud_upload_outlined,
                    subtitle: 'Queued/failed local items (no active upload)',
                  ),
                  StatCard(
                    title: 'Sync status',
                    value: syncStatus.connectionState.label,
                    icon: Icons.sync_outlined,
                    subtitle: 'No real sync running',
                    color: theme.colorScheme.tertiary,
                  ),
                ];

                return GridView.builder(
                  itemCount: cards.length,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    mainAxisExtent: 210,
                  ),
                  itemBuilder: (context, index) => cards[index],
                );
              },
            );
          },
          loading: () => const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Could not load local dashboard data: $error'),
            ),
          ),
        ),
        const SizedBox(height: 24),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;
            final quickActions = Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Quick actions',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        FilledButton.icon(
                          onPressed: () => context.go(AppRoute.addResource),
                          icon: const Icon(Icons.add),
                          label: const Text('Add resource'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => context.go(AppRoute.library),
                          icon: const Icon(Icons.menu_book_outlined),
                          label: const Text('Open library'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => context.go(AppRoute.offlineDrafts),
                          icon: const Icon(Icons.edit_note_outlined),
                          label: const Text('View drafts'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );

            final statusCard = Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'System status',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _StatusRow(
                      label: 'Local storage',
                      value: 'Ready (SQLite)',
                      color: Colors.green,
                    ),
                    const SizedBox(height: 8),
                    _StatusRow(
                      label: 'Backend auth',
                      value: 'Not configured',
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(height: 8),
                    _StatusRow(
                      label: 'Sync',
                      value: 'Idle / not connected',
                      color: theme.colorScheme.outline,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      AppConstants.adminProfileIdMissingNotice,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            );

            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: quickActions),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: statusCard),
                ],
              );
            }
            return Column(
              children: [
                quickActions,
                const SizedBox(width: 16),
                statusCard,
              ],
            );
          },
        ),
      ],
    );
  }
}

class _BackendNotice extends StatelessWidget {
  const _BackendNotice({required this.syncStatus});

  final SyncStatus syncStatus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              syncStatus.message,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}






