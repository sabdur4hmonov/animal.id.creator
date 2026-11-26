import 'dart:io';

import 'package:biolivestock_capture/ar_records.dart';
import 'package:biolivestock_capture/birth_records.dart';
import 'package:biolivestock_capture/birth_screen.dart';
import 'package:biolivestock_capture/field_store.dart';
import 'package:biolivestock_capture/growth_chart.dart';
import 'package:biolivestock_capture/local_profiles.dart';
import 'package:biolivestock_capture/localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'capture_screen_test.dart' show waitIdle;
import 'field_home_test.dart' show localized;
import 'helpers/design_capture.dart';

void main() {
  setUpAll(loadDesignFonts);
  for (final language in AppLanguage.values) {
    testWidgets('birth and graph fit 320x720 at 200% in ${language.code}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final (root, catalog, mother, child) = (await tester.runAsync(() async {
        final root = await Directory.systemTemp.createTemp('chorvam_birth_ui_');
        final store = FieldStore(root);
        await store.initialize();
        await store.saveOperator('SYNTHETIC');
        final mother =
            (await store.newAnimal('M', '', DateTime.utc(2024)))['label']
                as String;
        final child =
            (await store.newAnimal('C', '', DateTime.utc(2025)))['label']
                as String;
        await BirthRecords(store, 'cattle').save(
          label: child,
          birthDate: '2025-01-01',
          precision: 'estimated',
          sex: 'female',
          breed: 'Synthetic',
          notes: '',
          mother: mother,
        );
        final measurements = ArRecords(store);
        await measurements.save('scale_observation', {
          'label': mother,
          'species': 'cattle',
          'scale_kg': '380',
          'weighed_date': '2026-01-01',
        });
        await measurements.save('repeat_set', {
          'label': mother,
          'species': 'cattle',
          'valid': true,
          'weights_kg': {'trukhanovsky': '400'},
        });
        final catalog = ProfileCatalog(store);
        await catalog.refresh();
        return (root, catalog, mother, child);
      }))!;
      addTearDown(() => root.delete(recursive: true));
      final profile = catalog.get(mother)!;
      expect(catalog.offspringOf(profile).single['label'], child);
      await tester.pumpWidget(
        localized(
          BirthScreen(catalog: catalog, profile: profile),
          language,
          scale: 2,
        ),
      );
      await waitIdle(tester);
      expect(find.text('$child · 2025-01-01'), findsOneWidget);
      final formButton = find.byType(FilledButton);
      expect(formButton.hitTestable(), findsOneWidget);
      await tester.tap(formButton);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(
        localized(
          Scaffold(
            body: ListView(children: [GrowthChart(profile: profile)]),
          ),
          language,
          scale: 2,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
