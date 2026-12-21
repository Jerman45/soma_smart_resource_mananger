import '../models/resource_draft.dart';

abstract class DraftRepository {
  Future<List<ResourceDraft>> getDrafts();
  Future<ResourceDraft?> getDraftById(String id);
  Future<void> saveDraft(ResourceDraft draft);
  Future<void> deleteDraft(String id);
  Future<int> countDrafts();
  Future<int> countPendingUploads();
  Future<List<ResourceDraft>> findPotentialDuplicates({
    required String title,
    required String subject,
    required String category,
    String? originalFileName,
    String? excludeId,
  });
}
