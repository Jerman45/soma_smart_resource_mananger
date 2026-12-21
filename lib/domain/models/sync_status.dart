enum SyncConnectionState {
  notConfigured('Not configured'),
  unavailable('Unavailable'),
  ready('Ready'),
  syncing('Syncing');

  const SyncConnectionState(this.label);
  final String label;
}

class SyncStatus {
  const SyncStatus({
    required this.connectionState,
    required this.message,
    this.lastCheckedAt,
  });

  final SyncConnectionState connectionState;
  final String message;
  final DateTime? lastCheckedAt;
}
