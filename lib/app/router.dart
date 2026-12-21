import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../presentation/screens/add_resource/add_resource_screen.dart';
import '../presentation/screens/categories/categories_screen.dart';
import '../presentation/screens/dashboard/dashboard_screen.dart';
import '../presentation/screens/library/library_screen.dart';
import '../presentation/screens/offline_drafts/draft_detail_screen.dart';
import '../presentation/screens/offline_drafts/offline_drafts_screen.dart';
import '../presentation/screens/settings/settings_screen.dart';
import '../presentation/screens/sync_manager/sync_manager_screen.dart';
import '../presentation/screens/upload_queue/upload_queue_screen.dart';
import '../presentation/shell/app_shell.dart';

class AppRoute {
  const AppRoute._();

  static const String dashboard = '/dashboard';
  static const String library = '/library';
  static const String addResource = '/add-resource';
  static const String categories = '/categories';
  static const String offlineDrafts = '/offline-drafts';
  static const String uploadQueue = '/upload-queue';
  static const String syncManager = '/sync-manager';
  static const String settings = '/settings';

  static String editDraft(String id) => '/add-resource?draftId=$id';
  static String draftDetail(String id) => '/offline-drafts/$id';
}

final GoRouter appRouter = GoRouter(
  initialLocation: AppRoute.dashboard,
  routes: [
    ShellRoute(
      builder: (context, state, child) => AppShell(child: child),
      routes: [
        GoRoute(
          path: AppRoute.dashboard,
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: DashboardScreen()),
        ),
        GoRoute(
          path: AppRoute.library,
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: LibraryScreen()),
        ),
        GoRoute(
          path: AppRoute.addResource,
          pageBuilder: (context, state) {
            final draftId = state.uri.queryParameters['draftId'];
            return NoTransitionPage(child: AddResourceScreen(draftId: draftId));
          },
        ),
        GoRoute(
          path: AppRoute.categories,
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: CategoriesScreen()),
        ),
        GoRoute(
          path: AppRoute.offlineDrafts,
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: OfflineDraftsScreen()),
          routes: [
            GoRoute(
              path: ':id',
              pageBuilder: (context, state) => NoTransitionPage(
                child: DraftDetailScreen(draftId: state.pathParameters['id']!),
              ),
            ),
          ],
        ),
        GoRoute(
          path: AppRoute.uploadQueue,
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: UploadQueueScreen()),
        ),
        GoRoute(
          path: AppRoute.syncManager,
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: SyncManagerScreen()),
        ),
        GoRoute(
          path: AppRoute.settings,
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: SettingsScreen()),
        ),
      ],
    ),
  ],
  errorBuilder: (context, state) => Scaffold(
    body: Center(child: Text('Page not found: ${state.uri}')),
  ),
);
