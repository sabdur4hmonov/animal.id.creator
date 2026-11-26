import 'dart:io';

import 'package:biolivestock_capture/api_client.dart';
import 'package:biolivestock_capture/ar_records.dart';
import 'package:biolivestock_capture/capture_environment.dart';
import 'package:biolivestock_capture/field_report.dart';
import 'package:biolivestock_capture/field_report_screen.dart';
import 'package:biolivestock_capture/field_store.dart';
import 'package:biolivestock_capture/localization.dart';
import 'package:biolivestock_capture/offline_queue.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'capture_screen_test.dart' show waitFor;
import 'field_home_test.dart' show localized;
import 'helpers/design_capture.dart';

void main() {
  setUpAll(loadDesignFonts);
  test(
    'report reads actual attempts and QA reasons, leaving old unrecorded attempts unknown',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'chorvam_field_report_',
      );
      try {
        final store = FieldStore(root);
        await store.initialize();
        await store.saveOperator('SYNTHETIC');
        expect(await fieldReports(store), isEmpty);
        final attempt = CaptureAttempt(
          store,
          'cattle',
          'burst',
          DateTime(2026, 11, 16, 13),
        );
        await attempt.begin();
        await attempt.complete(
          'qc_rejected',
          reasons: {'blur': 4},
          seen: 16,
          analyzed: 4,
        );
        final early = CaptureAttempt(
          store,
          'cattle',
          'photo',
          DateTime(2026, 11, 16, 14),
        );
        await early.begin();
        final other = ArRecords(store);
        await other.save('match_decision', {
          'scan_key': 'absent',
          'label': 'L-NONE',
          'species': 'cattle',
          'action': 'existing',
          'chosen_candidate': true,
        });
        final report = (await fieldReports(store)).single;
        expect(report.visit, '2026-11-16');
        expect(report.data['attempts_recorded'], 2);
        expect(report.data['attempts_unfinished'], 1);
        expect(report.data['qc_rejected'], 1);
        expect(report.data['qc_reasons'], {
          'Blurry — hold steady and refocus': 4,
        });
        expect(report.data['burst_frames_seen'], 16);
        expect(report.data['average_seconds_per_timed_animal'], isNull);
        expect(report.data['matching']['repeat_total'], 0);
        expect(
          String.fromCharCodes(report.csv()),
          contains('qc_reasons.Blurry'),
        );
      } finally {
        await root.delete(recursive: true);
      }
    },
  );

  testWidgets(
    'field report exports a real PNG and CSV and keeps demo empty at large text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final (root, store) = (await tester.runAsync(() async {
        final root = await Directory.systemTemp.createTemp(
          'chorvam_report_ui_',
        );
        final store = FieldStore(root);
        await store.initialize();
        await store.saveOperator('SYNTHETIC');
        final attempt = CaptureAttempt(
          store,
          'cattle',
          'photo',
          DateTime(2026, 11, 16, 13),
        );
        await attempt.begin();
        await attempt.complete(
          'qc_rejected',
          reasons: {'Resolution too low': 1},
          jpegChecked: 1,
        );
        return (root, store);
      }))!;
      addTearDown(() => root.delete(recursive: true));
      final shares = <File>[];
      final env = CaptureEnvironment(
        api: ApiClient(),
        backend: 'http://fixture.invalid',
        operatorId: 'SYNTHETIC',
        openQueue: () async => OfflineQueue(root),
        openCamera: () async => throw UnsupportedError('Fixture'),
        gps: () async => null,
        deviceSignals: () async => {},
        quality: (_, _) async => throw UnsupportedError('Fixture'),
        exportDirectory: () async => root,
        share: (file, _) async => shares.add(file),
      );
      await tester.pumpWidget(
        localized(
          FieldReportScreen(store: store, environment: env),
          AppLanguage.english,
          scale: 2,
        ),
      );
      await waitFor(tester, find.text('2026-11-16'));
      for (final (index, label) in [
        'Share report CSV',
        'Share report PNG',
      ].indexed) {
        final button = find.text(label);
        await tester.scrollUntilVisible(button, 180);
        await tester.tap(button.hitTestable());
        for (var tries = 0; shares.length <= index && tries < 300; tries++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
        expect(shares.length, index + 1);
      }
      expect(shares.map((file) => file.path.split('.').last), ['csv', 'png']);
      final (csv, png) = (await tester.runAsync(
        () async => (
          await shares.first.readAsString(),
          await shares.last.readAsBytes(),
        ),
      ))!;
      expect(csv, contains('"2026-11-16","qc_rejected","1"'));
      expect(png.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
      await tester.pumpWidget(
        localized(
          const FieldReportScreen.demo(),
          AppLanguage.english,
          scale: 2,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No field report data'), findsOneWidget);
      expect(find.text('Share report CSV'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
