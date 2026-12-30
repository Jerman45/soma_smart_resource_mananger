/// Local sync state for a draft's journey to the backend.
///
/// These states are local-only bookkeeping for Phase 3A. They do NOT imply
/// any network activity has occurred; no upload is performed in this phase.
enum SyncState {
  notSynced('Not synced'),
  pendingUpload('Pending upload'),
  uploading('Uploading'),
  reconciling('Reconciling'),
  synced('Synced'),
  failed('Failed'),
  needsReview('Needs review');

  const SyncState(this.label);
  final String label;

  /// Whether this state represents a terminal, successfully-synced state.
  bool get isTerminalSuccess => this == SyncState.synced;

  /// Whether this state is an in-flight or ambiguous state that blocks
  /// starting a new logical upload attempt.
  bool get blocksNewAttempt =>
      this == SyncState.uploading || this == SyncState.reconciling;

  static SyncState fromName(String? value) {
    switch (value) {
      case 'pendingUpload':
        return SyncState.pendingUpload;
      case 'uploading':
        return SyncState.uploading;
      case 'reconciling':
        return SyncState.reconciling;
      case 'synced':
        return SyncState.synced;
      case 'failed':
        return SyncState.failed;
      case 'needsReview':
        return SyncState.needsReview;
      case 'notSynced':
      default:
        return SyncState.notSynced;
    }
  }
}
