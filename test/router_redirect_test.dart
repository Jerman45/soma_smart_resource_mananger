import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soma_smart_resource_mananger/app/router.dart';
import 'package:soma_smart_resource_mananger/application/providers.dart';
import 'package:soma_smart_resource_mananger/domain/models/resource.dart';
import 'package:soma_smart_resource_mananger/domain/models/resource_draft.dart';
import 'package:soma_smart_resource_mananger/domain/repositories/auth_repository.dart';

class _FakeAuthRepo implements AuthRepository {
  _FakeAuthRepo(this._session, {this.verifyError, this.events});
  final AuthSession? _session;
  final AuthFailure? verifyError;
  final Stream<AuthEvent>? events;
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
  Future<AuthSession?> getCurrentSession() async => _session;
  @override
  Future<AdminVerificationResult> verifyAdministrator({String? accessToken}) async {
    final err = verifyError;
    if (err != null) throw err;
    final session = _session;
    if (session == null) throw const AuthFailure('No session', code: 'unauthorized');
    return AdminVerificationResult(userId: session.userId, email: session.email, adminProfileId: 'admin-profile');
  }
  @override
  Stream<AuthEvent> authEvents() => events ?? const Stream.empty();
  @override
  String get statusLabel => 'fake';
}

void main() {
  testWidgets('unauthenticated user is redirected to login (protected route)', (tester) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(_FakeAuthRepo(null)),
    ]);
    addTearDown(container.dispose);
    final router = container.read(routerProvider);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(router.routeInformationProvider.value.uri.path, '/login');
  });

  testWidgets('authenticated admin opening login is redirected to dashboard', (tester) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(_FakeAuthRepo(const AuthSession(userId: 'u1', email: 'a@example.com', accessToken: 't1'))),
      draftsProvider.overrideWith((ref) async => <ResourceDraft>[]),
      sampleResourcesProvider.overrideWith((ref) async => <Resource>[]),
    ]);
    addTearDown(container.dispose);
    final router = container.read(routerProvider);
    router.go('/login');

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(router.routeInformationProvider.value.uri.path, '/dashboard');
  });

  testWidgets('verification unavailable keeps protected routes blocked (redirects to login)', (tester) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(_FakeAuthRepo(
        const AuthSession(userId: 'u1', email: 'a@example.com', accessToken: 't1'),
        verifyError: const AuthFailure('network', code: 'network_error', isTransient: true),
      )),
    ]);
    addTearDown(container.dispose);
    final router = container.read(routerProvider);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(router.routeInformationProvider.value.uri.path, '/login');
  });

  testWidgets('forbidden admin verification keeps protected routes blocked', (tester) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(_FakeAuthRepo(
        const AuthSession(userId: 'u1', email: 'a@example.com', accessToken: 't1'),
        verifyError: const AuthFailure('forbidden', code: 'forbidden'),
      )),
    ]);
    addTearDown(container.dispose);
    final router = container.read(routerProvider);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(router.routeInformationProvider.value.uri.path, '/login');
  });

  testWidgets('password recovery event redirects to reset-password and blocks admin access', (tester) async {
    final controller = StreamController<AuthEvent>.broadcast();
    addTearDown(controller.close);
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(_FakeAuthRepo(
        const AuthSession(userId: 'u1', email: 'a@example.com', accessToken: 'recovery-token'),
        events: controller.stream,
      )),
    ]);
    addTearDown(container.dispose);
    final router = container.read(routerProvider);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    controller.add(const AuthEvent(AuthEventType.passwordRecovery));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(router.routeInformationProvider.value.uri.path, '/reset-password');
  });
}
