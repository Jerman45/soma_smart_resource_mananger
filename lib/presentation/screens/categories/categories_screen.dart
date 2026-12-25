import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/providers.dart';
import '../../widgets/section_header.dart';

class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  static const List<_CategorySeed> _defaultCategories = [
    _CategorySeed(name: 'Lesson Notes', description: 'Structured lesson materials and notes.'),
    _CategorySeed(name: 'Revision', description: 'Revision guides and summaries.'),
    _CategorySeed(name: 'Workbook', description: 'Practice exercises and workbooks.'),
    _CategorySeed(name: 'Practical', description: 'Practical guides and lab/reference material.'),
    _CategorySeed(name: 'Assessment', description: 'Quizzes, tests, and assessment resources.'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final samplesAsync = ref.watch(sampleResourcesProvider);
    final draftsAsync = ref.watch(draftsProvider);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SectionHeader(
          title: 'Categories',
          subtitle:
              'Organize resources by category. This phase shows local/sample categories; backend-managed categories are not connected.',
        ),
        const SizedBox(height: 16),
        samplesAsync.when(
          data: (samples) {
            final drafts = draftsAsync.value ?? const [];
            final counts = <String, int>{};
            for (final c in _defaultCategories) {
              counts[c.name] = 0;
            }
            for (final r in samples) {
              counts[r.category] = (counts[r.category] ?? 0) + 1;
            }
            for (final d in drafts) {
              if (d.category.isNotEmpty) {
                counts[d.category] = (counts[d.category] ?? 0) + 1;
              }
            }

            final names = {
              ..._defaultCategories.map((c) => c.name),
              ...counts.keys.where((k) => k.isNotEmpty),
            }.toList()
              ..sort();

            return LayoutBuilder(
              builder: (context, constraints) {
                final crossAxisCount = constraints.maxWidth >= 1100
                    ? 3
                    : constraints.maxWidth >= 700
                        ? 2
                        : 1;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: names.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    mainAxisExtent: 140,
                  ),
                  itemBuilder: (context, index) {
                    final name = names[index];
                    final seed = _defaultCategories.where((c) => c.name == name).firstOrNull;
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.folder_outlined,
                                    color: Theme.of(context).colorScheme.primary),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text('${counts[name] ?? 0}'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              seed?.description ?? 'Category from local/sample resource data.',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            );
          },
          loading: () => const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Card(
            child: Padding(padding: const EdgeInsets.all(16), child: Text('Error: $e')),
          ),
        ),
      ],
    );
  }
}

class _CategorySeed {
  const _CategorySeed({required this.name, required this.description});
  final String name;
  final String description;
}
