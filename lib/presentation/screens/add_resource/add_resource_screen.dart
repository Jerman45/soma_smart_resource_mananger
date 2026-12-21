import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../app/router.dart';
import '../../../application/providers.dart';
import '../../../data/local/local_file_storage_service.dart';
import '../../../domain/models/resource.dart';
import '../../../domain/models/resource_draft.dart';
import '../../widgets/section_header.dart';

class AddResourceScreen extends ConsumerStatefulWidget {
  const AddResourceScreen({super.key, this.draftId});

  final String? draftId;

  @override
  ConsumerState<AddResourceScreen> createState() => _AddResourceScreenState();
}

class _AddResourceScreenState extends ConsumerState<AddResourceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _subjectController = TextEditingController();
  final _categoryController = TextEditingController();

  ResourceType _type = ResourceType.pdf;
  AcademicLevel _level = AcademicLevel.secondary;

  String? _pickedFilePath; // newly picked source path (not yet copied)
  String? _pickedCoverPath;
  String? _existingManagedFilePath;
  String? _existingManagedCoverPath;
  String? _originalFileName;
  String? _originalCoverName;
  int? _fileSizeBytes;
  bool _removeExistingFile = false;
  bool _removeExistingCover = false;

  bool _saving = false;
  bool _loadingDraft = false;
  ResourceDraft? _loadedDraft;
  String? _loadError;

  bool get _isEditing => widget.draftId != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      _loadDraft();
    }
  }

  Future<void> _loadDraft() async {
    setState(() {
      _loadingDraft = true;
      _loadError = null;
    });
    try {
      final draft = await ref.read(draftRepositoryProvider).getDraftById(widget.draftId!);
      if (!mounted) return;
      if (draft == null) {
        setState(() {
          _loadError = 'Draft not found. It may have been deleted.';
          _loadingDraft = false;
        });
        return;
      }
      _titleController.text = draft.title;
      _descriptionController.text = draft.description;
      _subjectController.text = draft.subject;
      _categoryController.text = draft.category;
      setState(() {
        _type = draft.type;
        _level = draft.level;
        _existingManagedFilePath = draft.filePath;
        _existingManagedCoverPath = draft.coverImagePath;
        _originalFileName = draft.originalFileName;
        _originalCoverName = draft.originalCoverName;
        _fileSizeBytes = draft.fileSizeBytes;
        _loadedDraft = draft;
        _loadingDraft = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Failed to load draft: $e';
        _loadingDraft = false;
      });
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _subjectController.dispose();
    _categoryController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx', 'txt', 'png', 'jpg', 'jpeg', 'mp4', 'mp3'],
    );
    final path = result?.path;
    if (path == null) return;
    setState(() {
      _pickedFilePath = path;
      _removeExistingFile = false;
      _originalFileName = path.split(RegExp(r'[\\/]')).last;
    });
  }

  Future<void> _pickCoverImage() async {
    final result = await FilePicker.pickFile(type: FileType.image);
    final path = result?.path;
    if (path == null) return;
    setState(() {
      _pickedCoverPath = path;
      _removeExistingCover = false;
      _originalCoverName = path.split(RegExp(r'[\\/]')).last;
    });
  }

  Future<bool> _confirmDuplicates(String draftId) async {
    final repo = ref.read(draftRepositoryProvider);
    final duplicates = await repo.findPotentialDuplicates(
      title: _titleController.text,
      subject: _subjectController.text,
      category: _categoryController.text,
      originalFileName: _originalFileName,
      excludeId: draftId,
    );
    if (duplicates.isEmpty || !mounted) return true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Possible duplicate draft'),
        content: Text(
          'A similar draft already exists (${duplicates.first.title}). '
          'Saving again may create a duplicate record. Do you want to continue?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save anyway')),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _save({required bool markReadyForUpload}) async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    final draftId = _loadedDraft?.id ?? widget.draftId ?? const Uuid().v4();
    setState(() => _saving = true);
    try {
      final storage = ref.read(localFileStorageServiceProvider);
      final repo = ref.read(draftRepositoryProvider);

      if (!_isEditing) {
        final proceed = await _confirmDuplicates(draftId);
        if (!proceed) {
          if (mounted) setState(() => _saving = false);
          return;
        }
      }

      String? managedFilePath = _removeExistingFile ? null : _existingManagedFilePath;
      String? managedCoverPath = _removeExistingCover ? null : _existingManagedCoverPath;
      String? originalFileName = _removeExistingFile ? null : _originalFileName;
      String? originalCoverName = _removeExistingCover ? null : _originalCoverName;
      int? fileSizeBytes = _removeExistingFile ? null : _fileSizeBytes;

      if (_pickedFilePath != null) {
        final imported = await storage.importResourceFile(draftId: draftId, sourcePath: _pickedFilePath!);
        // If replacing an existing managed file with a different path, delete old one.
        if (managedFilePath != null && managedFilePath != imported.managedPath) {
          await storage.deleteManagedFile(managedFilePath);
        }
        managedFilePath = imported.managedPath;
        originalFileName = imported.originalName;
        fileSizeBytes = imported.sizeBytes;
      }

      if (_pickedCoverPath != null) {
        final imported = await storage.importCoverImage(draftId: draftId, sourcePath: _pickedCoverPath!);
        if (managedCoverPath != null && managedCoverPath != imported.managedPath) {
          await storage.deleteManagedFile(managedCoverPath);
        }
        managedCoverPath = imported.managedPath;
        originalCoverName = imported.originalName;
      }

      // Preserve/migrate legacy (Phase 2B) file references into managed storage.
      if (_pickedFilePath == null && managedFilePath != null) {
        final ensured = await storage.ensureManagedResourceFile(
          draftId: draftId,
          existingPath: managedFilePath,
          originalFileName: originalFileName,
        );
        if (ensured != null) {
          managedFilePath = ensured.managedPath;
          originalFileName = ensured.originalName;
          fileSizeBytes = ensured.sizeBytes;
        }
      }
      if (_pickedCoverPath == null && managedCoverPath != null) {
        final ensured = await storage.ensureManagedCoverImage(
          draftId: draftId,
          existingPath: managedCoverPath,
          originalFileName: originalCoverName,
        );
        if (ensured != null) {
          managedCoverPath = ensured.managedPath;
          originalCoverName = ensured.originalName;
        }
      }

      if (_removeExistingFile && _pickedFilePath == null && _existingManagedFilePath != null) {
        await storage.deleteManagedFile(_existingManagedFilePath);
        managedFilePath = null;
        originalFileName = null;
        fileSizeBytes = null;
      }
      if (_removeExistingCover && _pickedCoverPath == null && _existingManagedCoverPath != null) {
        await storage.deleteManagedFile(_existingManagedCoverPath);
        managedCoverPath = null;
        originalCoverName = null;
      }

      final fileExists = await storage.fileExists(managedFilePath);
      if (markReadyForUpload && !fileExists) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cannot mark as ready: select a resource file that exists on this device.')),
        );
        setState(() => _saving = false);
        return;
      }

      final hasRequired = _titleController.text.trim().isNotEmpty &&
          _subjectController.text.trim().isNotEmpty &&
          _categoryController.text.trim().isNotEmpty;
      final status = (markReadyForUpload && hasRequired && fileExists)
          ? DraftStatus.readyForUpload
          : DraftStatus.incomplete;

      final now = DateTime.now();
      final draft = ResourceDraft(
        id: draftId,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        subject: _subjectController.text.trim(),
        category: _categoryController.text.trim(),
        type: _type,
        level: _level,
        status: status,
        createdAt: _loadedDraft?.createdAt ?? now,
        updatedAt: now,
        filePath: managedFilePath,
        coverImagePath: managedCoverPath,
        originalFileName: originalFileName,
        originalCoverName: originalCoverName,
        fileSizeBytes: fileSizeBytes,
      );

      await repo.saveDraft(draft);
      ref.invalidate(draftsProvider);
      ref.invalidate(draftByIdProvider(draftId));

      if (!mounted) return;
      final msg = _isEditing
          ? (status == DraftStatus.readyForUpload
              ? 'Draft updated and marked ready for upload (local only).'
              : 'Draft updated locally.')
          : (status == DraftStatus.readyForUpload
              ? 'Draft saved locally and marked ready for upload (local only).'
              : 'Draft saved locally.');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      context.go(AppRoute.offlineDrafts);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save draft: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_loadingDraft) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_loadError!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => context.go(AppRoute.offlineDrafts), child: const Text('Back to drafts')),
            ],
          ),
        ),
      );
    }

    final displayFileName = _pickedFilePath?.split(RegExp(r'[\\/]')).last
        ?? (_removeExistingFile ? null : (_originalFileName ?? _existingManagedFilePath?.split(RegExp(r'[\\/]')).last));
    final displayCoverName = _pickedCoverPath?.split(RegExp(r'[\\/]')).last
        ?? (_removeExistingCover ? null : (_originalCoverName ?? _existingManagedCoverPath?.split(RegExp(r'[\\/]')).last));

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        SectionHeader(
          title: _isEditing ? 'Edit Resource Draft' : 'Add Resource',
          subtitle: _isEditing
              ? 'Update this local draft. Files are kept in app-managed storage on this device. No upload happens.'
              : 'Prepare a resource locally. Files are copied into app-managed storage. No Supabase upload or sync happens in this phase.',
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: _titleController,
                    decoration: const InputDecoration(labelText: 'Resource title *', hintText: 'e.g. Introduction to Algebra'),
                    textInputAction: TextInputAction.next,
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Title is required' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _descriptionController,
                    decoration: const InputDecoration(labelText: 'Description', hintText: 'Brief description of the resource', alignLabelWithHint: true),
                    minLines: 3,
                    maxLines: 5,
                  ),
                  const SizedBox(height: 16),
                  LayoutBuilder(builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 700;
                    final left = [
                      TextFormField(
                        controller: _subjectController,
                        decoration: const InputDecoration(labelText: 'Subject *', hintText: 'e.g. Mathematics'),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Subject is required' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _categoryController,
                        decoration: const InputDecoration(labelText: 'Category *', hintText: 'e.g. Lesson Notes'),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Category is required' : null,
                      ),
                    ];
                    final right = [
                      DropdownButtonFormField<ResourceType>(
                        initialValue: _type,
                        decoration: const InputDecoration(labelText: 'Resource type'),
                        items: ResourceType.values.map((e) => DropdownMenuItem(value: e, child: Text(e.label))).toList(),
                        onChanged: (v) { if (v != null) setState(() => _type = v); },
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<AcademicLevel>(
                        initialValue: _level,
                        decoration: const InputDecoration(labelText: 'Academic level'),
                        items: AcademicLevel.values.map((e) => DropdownMenuItem(value: e, child: Text(e.label))).toList(),
                        onChanged: (v) { if (v != null) setState(() => _level = v); },
                      ),
                    ];
                    if (wide) {
                      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: Column(children: left)),
                        const SizedBox(width: 16),
                        Expanded(child: Column(children: right)),
                      ]);
                    }
                    return Column(children: [...left, ...right]);
                  }),
                  const SizedBox(height: 20),
                  Text('Files', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  _FilePickerRow(
                    label: 'Resource file',
                    value: displayFileName,
                    hint: 'No file selected (required to mark ready for upload)',
                    onPick: _pickFile,
                    onClear: (displayFileName == null)
                        ? null
                        : () => setState(() {
                              _pickedFilePath = null;
                              _removeExistingFile = true;
                              _originalFileName = null;
                              _fileSizeBytes = null;
                            }),
                    icon: Icons.attach_file,
                  ),
                  const SizedBox(height: 10),
                  _FilePickerRow(
                    label: 'Cover image (optional)',
                    value: displayCoverName,
                    hint: 'No cover image selected',
                    onPick: _pickCoverImage,
                    onClear: (displayCoverName == null)
                        ? null
                        : () => setState(() {
                              _pickedCoverPath = null;
                              _removeExistingCover = true;
                              _originalCoverName = null;
                            }),
                    icon: Icons.image_outlined,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Selected files are copied into app-managed local storage when you save.',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilledButton.icon(
                        onPressed: _saving ? null : () => _save(markReadyForUpload: false),
                        icon: _saving
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.save_outlined),
                        label: Text(_isEditing ? 'Save changes' : 'Save as draft'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _saving ? null : () => _save(markReadyForUpload: true),
                        icon: const Icon(Icons.check_circle_outline),
                        label: const Text('Mark ready for upload (local)'),
                      ),
                      Text(
                        'No upload/sync is performed.',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FilePickerRow extends StatelessWidget {
  const _FilePickerRow({
    required this.label,
    required this.value,
    required this.hint,
    required this.onPick,
    required this.onClear,
    required this.icon,
  });

  final String label;
  final String? value;
  final String hint;
  final VoidCallback onPick;
  final VoidCallback? onClear;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 2),
                Text(
                  value ?? hint,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(onPressed: onPick, child: const Text('Choose')),
          if (onClear != null) ...[
            const SizedBox(width: 8),
            IconButton(onPressed: onClear, tooltip: 'Clear', icon: const Icon(Icons.close)),
          ],
        ],
      ),
    );
  }
}


