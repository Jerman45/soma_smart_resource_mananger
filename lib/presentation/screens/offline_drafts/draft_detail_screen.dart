import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/router.dart';
import '../../../application/providers.dart';
import '../../../domain/models/resource_draft.dart';
import '../../widgets/empty_state.dart';

class DraftDetailScreen extends ConsumerWidget {
  const DraftDetailScreen({super.key, required this.draftId});

  final String draftId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draftAsync = ref.watch(draftByIdProvider(draftId));
    return Padding(
      padding: const EdgeInsets.all(24),
      child: draftAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load draft: $e')),
        data: (draft) {
          if (draft == null) {
            return EmptyState(
              icon: Icons.search_off_outlined,
              title: 'Draft not found',
              message: 'This draft may have been deleted.',
              action: FilledButton(
                onPressed: () => context.go(AppRoute.offlineDrafts),
                child: const Text('Back to drafts'),
              ),
            );
          }
          return _DetailBody(draft: draft);
        },
      ),
    );
  }
}

class _DetailBody extends ConsumerWidget {
  const _DetailBody({required this.draft});
  final ResourceDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final fmt = DateFormat('yyyy-MM-dd HH:mm');
    final fileExists = draft.filePath != null && File(draft.filePath!).existsSync();
    final coverExists = draft.coverImagePath != null && File(draft.coverImagePath!).existsSync();

    return ListView(
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(draft.title, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _StatusChip(status: draft.status),
                      if (draft.hasFile && !fileExists)
                        Chip(
                          avatar: Icon(Icons.warning_amber_rounded, size: 18, color: theme.colorScheme.error),
                          label: const Text('Missing local file'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => context.go(AppRoute.editDraft(draft.id)),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go(AppRoute.offlineDrafts),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Back'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Row(label: 'Subject', value: draft.subject),
                _Row(label: 'Category', value: draft.category),
                _Row(label: 'Type', value: draft.type.label),
                _Row(label: 'Academic level', value: draft.level.label),
                _Row(label: 'Status', value: draft.status.label),
                _Row(label: 'Created', value: fmt.format(draft.createdAt.toLocal())),
                _Row(label: 'Updated', value: fmt.format(draft.updatedAt.toLocal())),
                _Row(label: 'Resource file', value: draft.displayFileName),
                _Row(label: 'File exists on device', value: draft.hasFile ? (fileExists ? 'Yes' : 'No (missing or moved)') : 'No file attached'),
                _Row(label: 'Cover image', value: draft.displayCoverName ?? 'None'),
                _Row(label: 'Cover exists on device', value: draft.coverImagePath == null ? 'N/A' : (coverExists ? 'Yes' : 'No (missing or moved)')),
                if (draft.fileSizeBytes != null) _Row(label: 'File size', value: _formatBytes(draft.fileSizeBytes!)),
                const SizedBox(height: 12),
                Text('Description', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(draft.description.isEmpty ? 'No description.' : draft.description),
                if (draft.lastError != null && draft.lastError!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Last error', style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.error, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(draft.lastError!),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'This draft is stored locally on this device. "Ready for upload" means local preparation is complete; no upload has been performed and sync is not connected.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        ),
      ],
    );
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    final mb = kb / 1024;
    return '${mb.toStringAsFixed(2)} MB';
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
    return Chip(
      label: Text(status.label),
      backgroundColor: bg,
      labelStyle: TextStyle(color: fg),
      side: BorderSide.none,
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 170, child: Text(label, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
