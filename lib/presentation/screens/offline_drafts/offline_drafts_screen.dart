import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/router.dart';
import '../../../application/providers.dart';
import '../../../domain/models/resource_draft.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';

class OfflineDraftsScreen extends ConsumerStatefulWidget {
  const OfflineDraftsScreen({super.key});

  @override
  ConsumerState<OfflineDraftsScreen> createState() => _OfflineDraftsScreenState();
}

class _OfflineDraftsScreenState extends ConsumerState<OfflineDraftsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final draftsAsync = ref.watch(draftsProvider);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Offline Drafts',
            subtitle:
                'Manage locally saved resource drafts. Incomplete drafts need more info/file; ready drafts are prepared locally but not uploaded.',
            trailing: FilledButton.icon(
              onPressed: () => context.go(AppRoute.addResource),
              icon: const Icon(Icons.add),
              label: const Text('New draft'),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search drafts by title, subject, or category',
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: draftsAsync.when(
              data: (drafts) {
                final local = drafts.where((d) => d.status.isLocalDraft).toList();
                final q = _query.trim().toLowerCase();
                final filtered = q.isEmpty
                    ? local
                    : local.where((d) {
                        return d.title.toLowerCase().contains(q) ||
                            d.subject.toLowerCase().contains(q) ||
                            d.category.toLowerCase().contains(q) ||
                            d.type.label.toLowerCase().contains(q);
                      }).toList();
                if (local.isEmpty) {
                  return EmptyState(
                    icon: Icons.edit_note_outlined,
                    title: 'No offline drafts',
                    message:
                        'Save a resource as a draft to see it here. Drafts are stored locally in SQLite on this device.',
                    action: OutlinedButton.icon(
                      onPressed: () => context.go(AppRoute.addResource),
                      icon: const Icon(Icons.add),
                      label: const Text('Create draft'),
                    ),
                  );
                }
                if (filtered.isEmpty) {
                  return const EmptyState(
                    icon: Icons.search_off_outlined,
                    title: 'No matching drafts',
                    message: 'Try a different search term.',
                  );
                }
                return ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => _DraftCard(draft: filtered[index]),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Failed to load drafts: $e')),
            ),
          ),
        ],
      ),
    );
  }
}

class _DraftCard extends ConsumerWidget {
  const _DraftCard({required this.draft});
  final ResourceDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final fmt = DateFormat('yyyy-MM-dd HH:mm');
    final fileExists = draft.filePath != null && File(draft.filePath!).existsSync();
    final missingFile = draft.hasFile && !fileExists;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.go(AppRoute.draftDetail(draft.id)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(draft.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text(
                          '${draft.subject} • ${draft.category} • ${draft.type.label} • ${draft.level.label}',
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _StatusChip(status: draft.status),
                ],
              ),
              if (draft.description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(draft.description, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  _Meta(icon: Icons.schedule, text: 'Updated ${fmt.format(draft.updatedAt.toLocal())}'),
                  _Meta(icon: Icons.attach_file, text: draft.displayFileName),
                  if (missingFile)
                    _Meta(icon: Icons.warning_amber_rounded, text: 'Missing local file', color: theme.colorScheme.error),
                  if (draft.coverImagePath != null)
                    const _Meta(icon: Icons.image_outlined, text: 'Cover image attached'),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => context.go(AppRoute.draftDetail(draft.id)),
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('Open'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => context.go(AppRoute.editDraft(draft.id)),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                  ),
                  TextButton.icon(
                    onPressed: () => _confirmDelete(context, ref),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete draft?'),
        content: Text('Delete "${draft.title}" from this device? Managed local files for this draft will also be removed. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(draftRepositoryProvider).deleteDraft(draft.id);
      ref.invalidate(draftsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Draft deleted locally.')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to delete draft: $e')));
      }
    }
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final DraftStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = switch (status) {
      DraftStatus.readyForUpload => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
      DraftStatus.incomplete => (scheme.secondaryContainer, scheme.onSecondaryContainer),
      DraftStatus.pendingUpload => (scheme.primaryContainer, scheme.onPrimaryContainer),
      DraftStatus.failed => (scheme.errorContainer, scheme.onErrorContainer),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(status.label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg, fontWeight: FontWeight.w600)),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text, this.color});
  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: c),
        const SizedBox(width: 4),
        Text(text, style: theme.textTheme.bodySmall?.copyWith(color: c)),
      ],
    );
  }
}
