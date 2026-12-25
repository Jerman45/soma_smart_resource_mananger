import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../data/local/app_database.dart';
import '../data/local/local_draft_repository.dart';
import '../data/local/local_file_storage_service.dart';
import '../data/local/sample_resource_repository.dart';
import '../data/services/supabase_auth_service.dart';
import '../domain/models/resource.dart';
import '../domain/models/resource_draft.dart';
import '../domain/models/sync_status.dart';
import '../domain/repositories/auth_repository.dart';
import '../domain/repositories/draft_repository.dart';
import '../domain/repositories/resource_repository.dart';
import 'auth_controller.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  return AppDatabase.instance;
});

final localFileStorageServiceProvider = Provider<LocalFileStorageService>((ref) {
  return const LocalFileStorageService();
});

final draftRepositoryProvider = Provider<DraftRepository>((ref) {
  return LocalDraftRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(localFileStorageServiceProvider),
  );
});

final resourceRepositoryProvider = Provider<ResourceRepository>((ref) {
  return const SampleResourceRepository();
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return SupabaseAuthService();
});

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

final draftsProvider = FutureProvider<List<ResourceDraft>>((ref) async {
  final repo = ref.watch(draftRepositoryProvider);
  return repo.getDrafts();
});

final draftByIdProvider = FutureProvider.family<ResourceDraft?, String>((ref, id) async {
  final repo = ref.watch(draftRepositoryProvider);
  return repo.getDraftById(id);
});

final sampleResourcesProvider = FutureProvider<List<Resource>>((ref) async {
  final repo = ref.watch(resourceRepositoryProvider);
  return repo.getResources();
});

final syncStatusProvider = Provider<SyncStatus>((ref) {
  return const SyncStatus(
    connectionState: SyncConnectionState.notConfigured,
    message:
        '${AppConstants.adminProfileIdMissingNotice} '
        'No sync has been started.',
  );
});

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.system;

  void setMode(ThemeMode mode) {
    state = mode;
  }

  void toggle() {
    state = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);
