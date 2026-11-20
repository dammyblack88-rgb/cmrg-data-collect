import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cmrg_data_collect/app.dart';

void main() {
  testWidgets('field telemetry shows GPS accuracy, vault and sync state', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: FieldTelemetryHeader(
            gpsStatus: 'GPS lock acquired',
            gpsAccuracy: 12.4,
            gpsLocked: true,
            gpsAcquiring: false,
            vaultReady: true,
            syncConfigured: true,
            syncing: false,
            pendingCount: 2,
          ),
        ),
      ),
    );

    expect(find.text('GPS lock acquired · ±12 m'), findsOneWidget);
    expect(find.text('GPS ±12 m'), findsOneWidget);
    expect(find.text('VAULT SECURED'), findsOneWidget);
    expect(find.text('2 queued'), findsOneWidget);
  });
}
