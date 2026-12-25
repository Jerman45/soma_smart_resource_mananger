import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/auth_controller.dart';
import '../../../application/providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../widgets/section_header.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final authRepo = ref.watch(authRepositoryProvider);
    final auth = ref.watch(authControllerProvider);
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SectionHeader(
          title: 'Settings',
          subtitle: 'Application preferences and environment status.',
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Appearance', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(value: ThemeMode.system, label: Text('System'), icon: Icon(Icons.brightness_auto)),
                    ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode)),
                    ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode)),
                  ],
                  selected: {themeMode},
                  onSelectionChanged: (selection) {
                    ref.read(themeModeProvider.notifier).setMode(selection.first);
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Account', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                _InfoRow(label: 'Signed in as', value: auth.email ?? 'Not signed in'),
                _InfoRow(label: 'Access', value: _authLabel(auth.status)),
                _InfoRow(label: 'Auth service', value: authRepo.statusLabel),
                if (auth.status == AuthFlowStatus.authorizationDenied && auth.message != null) ...[
                  const SizedBox(height: 8),
                  Text(auth.message!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
                ],
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: auth.status == AuthFlowStatus.unauthenticated ? null : () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Sign out?'),
                          content: const Text(
                            'You will be signed out on this device. Any unsynced local drafts will remain on this device.',
                          ),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sign out')),
                          ],
                        ),
                      );
                      if (confirmed == true) {
                        await ref.read(authControllerProvider.notifier).signOut();
                      }
                    },
                    icon: const Icon(Icons.logout),
                    label: const Text('Sign out'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Backend status', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                const _InfoRow(label: 'Staging project', value: 'xjouxhpmojxpdjbqmstj'),
                _InfoRow(label: 'Authentication', value: auth.status == AuthFlowStatus.authenticated ? 'Verified administrator session' : _authLabel(auth.status)),
                const _InfoRow(label: 'Resource sync', value: 'Not connected (Phase 2D.3 - upload/sync not implemented)'),
                const SizedBox(height: 8),
                Text(
                  'Native Supabase Auth is used for sign-in. Administrator access is verified server-side by the backend admin-session function.',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('About', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                const _InfoRow(label: 'Application', value: AppConstants.appName),
                const _InfoRow(label: 'Brand', value: AppConstants.brandName),
                const _InfoRow(label: 'Platform targets', value: 'Windows desktop, Android mobile'),
                const _InfoRow(label: 'Local storage', value: 'SQLite (used for drafts)'),
                const _InfoRow(label: 'Version', value: '1.0.0+1'),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static String _authLabel(AuthFlowStatus status) {
    switch (status) {
      case AuthFlowStatus.restoring:
        return 'Restoring session...';
      case AuthFlowStatus.unauthenticated:
        return 'Not signed in';
      case AuthFlowStatus.signingIn:
        return 'Signing in...';
      case AuthFlowStatus.verifying:
        return 'Verifying administrator access...';
      case AuthFlowStatus.authenticated:
        return 'Administrator verified';
      case AuthFlowStatus.authorizationDenied:
        return 'Signed in but not authorized as administrator';
      case AuthFlowStatus.verificationUnavailable:
        return 'Session found but administrator verification unavailable (offline/server issue)';
      case AuthFlowStatus.passwordRecovery:
        return 'Password recovery in progress';
      case AuthFlowStatus.passwordResetting:
        return 'Updating password...';
    }
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});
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
          SizedBox(width: 160, child: Text(label, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}


