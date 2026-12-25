import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soma_smart_resource_mananger/app/app.dart';
import 'package:soma_smart_resource_mananger/application/providers.dart';
import 'package:soma_smart_resource_mananger/domain/models/resource.dart';
import 'package:soma_smart_resource_mananger/domain/models/resource_draft.dart';
import 'package:soma_smart_resource_mananger/domain/models/sync_status.dart';
import 'package:soma_smart_resource_mananger/domain/repositories/auth_repository.dart';

class _FakeAuthRepo implements AuthRepository {
  @override
  Future<void> initialize() async {}
  @override
  Future<AuthSession> signInWithPassword({required String email, required String password}) async => throw UnimplementedError();
  @override
  Future<void> requestPasswordResetEmail({required String email}) async {}
  @override
  Future<void> updatePassword({required String newPassword}) async {}
  @override
  Future<void> handleAuthCallbackUri(Uri uri) async {}
  @override
  Future<AuthSession?> refreshSession() async => null;
  @override
  Future<void> signOutLocal() async {}
  @override
  Future<void> signOutRemoteBestEffort(String accessToken) async {}
  @override
  Future<AuthSession?> getCurrentSession() async => const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'token');
  @override
  Future<AdminVerificationResult> verifyAdministrator({String? accessToken}) async =>
      const AdminVerificationResult(userId: 'u1', email: 'admin@example.com', adminProfileId: 'admin-profile');
  @override
  Stream<AuthEvent> authEvents() => const Stream.empty();
  @override
  String get statusLabel => 'fake';
}

void main() {
  testWidgets('App shell renders dashboard on desktop layout when authenticated', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
          draftsProvider.overrideWith((ref) async => <ResourceDraft>[]),
          sampleResourcesProvider.overrideWith((ref) async => <Resource>[]),
          syncStatusProvider.overrideWithValue(
            const SyncStatus(
              connectionState: SyncConnectionState.notConfigured,
              message: 'Not configured',
            ),
          ),
        ],
        child: const SomaSmartResourceManagerApp(),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Dashboard'), findsWidgets);
    expect(find.text('SOMA SMART'), findsWidgets);
    expect(find.text('Resource Manager'), findsWidgets);
  });
}


