import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class ManagedFileResult {
  const ManagedFileResult({
    required this.managedPath,
    required this.originalName,
    required this.sizeBytes,
  });

  final String managedPath;
  final String originalName;
  final int sizeBytes;
}

class LocalFileStorageService {
  const LocalFileStorageService();

  Future<Directory> _baseDir() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, 'managed_drafts'));
    await dir.create(recursive: true);
    return dir;
  }

  Future<Directory> draftDir(String draftId) async {
    final base = await _baseDir();
    final dir = Directory(p.join(base.path, _safeSegment(draftId)));
    await dir.create(recursive: true);
    return dir;
  }

  Future<ManagedFileResult> importResourceFile({
    required String draftId,
    required String sourcePath,
  }) async {
    return _importFile(
      draftId: draftId,
      sourcePath: sourcePath,
      prefix: 'resource',
    );
  }

  Future<ManagedFileResult> importCoverImage({
    required String draftId,
    required String sourcePath,
  }) async {
    return _importFile(
      draftId: draftId,
      sourcePath: sourcePath,
      prefix: 'cover',
    );
  }

  Future<ManagedFileResult> _importFile({
    required String draftId,
    required String sourcePath,
    required String prefix,
  }) async {
    final source = File(sourcePath);
    if (!await source.exists()) {
      throw const FileSystemException('Selected file is not accessible.');
    }

    final ext = p.extension(sourcePath).toLowerCase();
    final safeExt = ext.isEmpty ? '' : ext;
    final dir = await draftDir(draftId);
    final targetPath = p.join(dir.path, '$prefix$safeExt');

    // If re-picking the same already-managed path, keep it.
    if (p.normalize(source.absolute.path) == p.normalize(File(targetPath).absolute.path)) {
      final size = await source.length();
      return ManagedFileResult(
        managedPath: targetPath,
        originalName: p.basename(sourcePath),
        sizeBytes: size,
      );
    }

    // Remove previous managed file with same prefix but different extension.
    await for (final entity in dir.list()) {
      if (entity is File && p.basenameWithoutExtension(entity.path) == prefix) {
        if (p.normalize(entity.absolute.path) != p.normalize(File(targetPath).absolute.path)) {
          await entity.delete();
        }
      }
    }

    final copied = await source.copy(targetPath);
    final size = await copied.length();
    return ManagedFileResult(
      managedPath: copied.path,
      originalName: p.basename(sourcePath),
      sizeBytes: size,
    );
  }

  Future<void> deleteManagedFile(String? path) async {
    if (path == null || path.trim().isEmpty) return;
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<void> deleteDraftFiles(String draftId) async {
    final base = await _baseDir();
    final dir = Directory(p.join(base.path, _safeSegment(draftId)));
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  Future<bool> isManagedPath(String? path, String draftId) async {
    if (path == null || path.trim().isEmpty) return false;
    final dir = await draftDir(draftId);
    final normalizedPath = p.normalize(File(path).absolute.path);
    final normalizedDir = p.normalize(dir.absolute.path);
    return p.isWithin(normalizedDir, normalizedPath) || normalizedPath == normalizedDir;
  }

  Future<ManagedFileResult?> ensureManagedResourceFile({
    required String draftId,
    required String? existingPath,
    required String? originalFileName,
  }) async {
    if (existingPath == null || existingPath.trim().isEmpty) return null;
    if (await isManagedPath(existingPath, draftId)) {
      final file = File(existingPath);
      if (!await file.exists()) return null;
      return ManagedFileResult(
        managedPath: existingPath,
        originalName: (originalFileName != null && originalFileName.trim().isNotEmpty)
            ? originalFileName
            : p.basename(existingPath),
        sizeBytes: await file.length(),
      );
    }
    // Legacy (Phase 2B) path outside managed storage: copy into managed storage.
    final source = File(existingPath);
    if (!await source.exists()) return null;
    return importResourceFile(draftId: draftId, sourcePath: existingPath);
  }

  Future<ManagedFileResult?> ensureManagedCoverImage({
    required String draftId,
    required String? existingPath,
    required String? originalFileName,
  }) async {
    if (existingPath == null || existingPath.trim().isEmpty) return null;
    if (await isManagedPath(existingPath, draftId)) {
      final file = File(existingPath);
      if (!await file.exists()) return null;
      return ManagedFileResult(
        managedPath: existingPath,
        originalName: (originalFileName != null && originalFileName.trim().isNotEmpty)
            ? originalFileName
            : p.basename(existingPath),
        sizeBytes: await file.length(),
      );
    }
    final source = File(existingPath);
    if (!await source.exists()) return null;
    return importCoverImage(draftId: draftId, sourcePath: existingPath);
  }

  Future<bool> fileExists(String? path) async {
    if (path == null || path.trim().isEmpty) return false;
    return File(path).exists();
  }

  String _safeSegment(String value) {
    return value.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
  }
}

