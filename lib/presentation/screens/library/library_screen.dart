import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/providers.dart';
import '../../../domain/models/resource.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  String _query = '';
  String _subject = 'All';
  String _category = 'All';
  String _type = 'All';

  @override
  Widget build(BuildContext context) {
    final resourcesAsync = ref.watch(sampleResourcesProvider);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: resourcesAsync.when(
        data: (resources) => _buildContent(context, resources),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load resources: $e')),
      ),
    );
  }

  Widget _buildContent(BuildContext context, List<Resource> resources) {
    final subjects = ['All', ...{for (final r in resources) r.subject}];
    final categories = ['All', ...{for (final r in resources) r.category}];
    final types = ['All', ...ResourceType.values.map((e) => e.label)];

    final filtered = resources.where((r) {
      final q = _query.trim().toLowerCase();
      final matchesQuery = q.isEmpty ||
          r.title.toLowerCase().contains(q) ||
          r.description.toLowerCase().contains(q) ||
          r.subject.toLowerCase().contains(q);
      final matchesSubject = _subject == 'All' || r.subject == _subject;
      final matchesCategory = _category == 'All' || r.category == _category;
      final matchesType = _type == 'All' || r.type.label == _type;
      return matchesQuery && matchesSubject && matchesCategory && matchesType;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Resource Library',
          subtitle:
              'Browse local/sample resources. Real backend records are not connected in this phase.',
        ),
        const SizedBox(height: 12),
        _SampleBanner(),
        const SizedBox(height: 16),
        _Filters(
          query: _query,
          subject: _subject,
          category: _category,
          type: _type,
          subjects: subjects,
          categories: categories,
          types: types,
          onQueryChanged: (v) => setState(() => _query = v),
          onSubjectChanged: (v) => setState(() => _subject = v),
          onCategoryChanged: (v) => setState(() => _category = v),
          onTypeChanged: (v) => setState(() => _type = v),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: filtered.isEmpty
              ? const EmptyState(
                  icon: Icons.search_off_outlined,
                  title: 'No resources found',
                  message:
                      'Try adjusting your search or filters. When real backend data is connected, published resources will appear here.',
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 900;
                    if (wide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _ResourceList(
                              resources: filtered,
                              onSelect: (r) => _showDetails(context, r),
                            ),
                          ),
                        ],
                      );
                    }
                    return _ResourceList(
                      resources: filtered,
                      onSelect: (r) => _showDetails(context, r),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _showDetails(BuildContext context, Resource resource) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(resource.title),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DetailRow(label: 'Source', value: resource.sourceLabel),
                _DetailRow(label: 'Subject', value: resource.subject),
                _DetailRow(label: 'Category', value: resource.category),
                _DetailRow(label: 'Type', value: resource.type.label),
                _DetailRow(label: 'Level', value: resource.level.label),
                _DetailRow(label: 'File', value: resource.fileName ?? 'None'),
                _DetailRow(
                  label: 'Published',
                  value: resource.isPublished
                      ? 'Yes (verified backend only)'
                      : 'No / sample local record',
                ),
                const SizedBox(height: 12),
                Text(
                  'Description',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(resource.description),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _SampleBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.tertiaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(Icons.science_outlined, size: 18, color: theme.colorScheme.tertiary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Showing clearly labeled sample data for visual development. Sample records are not mixed with real backend records.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _Filters extends StatelessWidget {
  const _Filters({
    required this.query,
    required this.subject,
    required this.category,
    required this.type,
    required this.subjects,
    required this.categories,
    required this.types,
    required this.onQueryChanged,
    required this.onSubjectChanged,
    required this.onCategoryChanged,
    required this.onTypeChanged,
  });

  final String query;
  final String subject;
  final String category;
  final String type;
  final List<String> subjects;
  final List<String> categories;
  final List<String> types;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<String> onSubjectChanged;
  final ValueChanged<String> onCategoryChanged;
  final ValueChanged<String> onTypeChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 320,
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Search resources...',
              prefixIcon: Icon(Icons.search),
              isDense: true,
            ),
            onChanged: onQueryChanged,
          ),
        ),
        _Dropdown(
          label: 'Subject',
          value: subject,
          items: subjects,
          onChanged: onSubjectChanged,
        ),
        _Dropdown(
          label: 'Category',
          value: category,
          items: categories,
          onChanged: onCategoryChanged,
        ),
        _Dropdown(
          label: 'Type',
          value: type,
          items: types,
          onChanged: onTypeChanged,
        ),
      ],
    );
  }
}

class _Dropdown extends StatelessWidget {
  const _Dropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<String> items;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 190,
      child: DropdownButtonFormField<String>(
        initialValue: value,
        isDense: true,
        decoration: InputDecoration(labelText: label),
        items: items
            .map((e) => DropdownMenuItem<String>(value: e, child: Text(e)))
            .toList(),
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
  }
}

class _ResourceList extends StatelessWidget {
  const _ResourceList({required this.resources, required this.onSelect});

  final List<Resource> resources;
  final ValueChanged<Resource> onSelect;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: resources.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final r = resources[index];
        return Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: CircleAvatar(
              child: Icon(_iconForType(r.type)),
            ),
            title: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${r.subject} • ${r.category} • ${r.type.label} • ${r.level.label}\n${r.sourceLabel}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => onSelect(r),
          ),
        );
      },
    );
  }

  IconData _iconForType(ResourceType type) {
    switch (type) {
      case ResourceType.pdf:
        return Icons.picture_as_pdf_outlined;
      case ResourceType.video:
        return Icons.play_circle_outline;
      case ResourceType.image:
        return Icons.image_outlined;
      case ResourceType.document:
        return Icons.description_outlined;
      case ResourceType.audio:
        return Icons.audio_file_outlined;
      case ResourceType.link:
        return Icons.link_outlined;
      case ResourceType.other:
        return Icons.insert_drive_file_outlined;
    }
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
