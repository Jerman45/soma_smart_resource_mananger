import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soma_smart_resource_mananger/app/app.dart';
import 'package:soma_smart_resource_mananger/application/providers.dart';
import 'package:soma_smart_resource_mananger/domain/models/resource.dart';
import 'package:soma_smart_resource_mananger/domain/models/resource_draft.dart';
import 'package:soma_smart_resource_mananger/domain/models/sync_status.dart';

void main() {
  testWidgets('App shell renders dashboard on desktop layout', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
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

    await tester.pumpAndSettle();

    expect(find.text('Dashboard'), findsWidgets);
    expect(find.text('SOMA SMART'), findsOneWidget);
    expect(find.text('Resource Manager'), findsOneWidget);
  });
}
