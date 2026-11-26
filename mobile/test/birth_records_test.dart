import 'dart:io';

import 'package:biolivestock_capture/birth_records.dart';
import 'package:biolivestock_capture/bundled_configs.dart';
import 'package:biolivestock_capture/capture_environment.dart';
import 'package:biolivestock_capture/field_store.dart';
import 'package:biolivestock_capture/growth_chart.dart';
import 'package:biolivestock_capture/local_profiles.dart';
import 'package:biolivestock_capture/local_registration.dart';
import 'package:biolivestock_capture/offline_queue.dart';
import 'package:biolivestock_capture/queue_backup.dart';
import 'package:flutter_test/flutter_test.dart';

import 'local_registration_test.dart' show RegistrationFake;

class _BirthApi extends RegistrationFake {
  final sent = <(String, String, Map<String, dynamic>)>[];
  final saved = <String, Map<String, dynamic>>{};

  @override
  Future<Map<String, dynamic>> registryPost(
    String path,
    Map<String, dynamic> body,
    String key,
  ) async {
    if (!path.endsWith('/birth')) return super.registryPost(path, body, key);
    sent.add((path, key, Map.of(body)));
    final first = saved.isEmpty;
    final result = saved.putIfAbsent(
      key,
      () => {
        ...body,
        'id': 'd3953b91-824a-4b27-80a4-30743bfa1e9a',
        'animal_id': path.split('/').reversed.elementAt(1),
        'species': 'cattle',
        'actor_id': 'TEST-OP',
      },
    );
    if (first) throw const SocketException('Synthetic lost response');
    return result;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'mapped birth replay keeps the key, body and confirmed mother ID after restart',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'chorvam_birth_replay_',
      );
      addTearDown(() => root.delete(recursive: true));
      final api = _BirthApi();
      final environment = CaptureEnvironment(
        api: api,
        backend: 'http://fixture.invalid',
        operatorId: 'TEST-OP',
        openQueue: () async => OfflineQueue(root),
        openCamera: () async => throw UnsupportedError('Fixture'),
        gps: () async => null,
        deviceSignals: () async => {},
        quality: (_, _) async => throw UnsupportedError('Fixture'),
        exportDirectory: () async => root,
        share: (_, _) async {},
      );
      final config = await bundledConfig('business_configs-cattle.yaml');
      final store = FieldStore(root);
      await store.initialize();
      await store.saveOperator(environment.operatorId);
      final child =
          (await store.newAnimal('Child', '', DateTime.utc(2025)))['label']
              as String;
      final mother =
          (await store.newAnimal('Mother', '', DateTime.utc(2025)))['label']
              as String;
      final registration = LocalRegistration(
        ProfileCatalog(store),
        OfflineQueue(root),
        environment,
        config,
      );
      final journal = BirthRecords(store, 'cattle');
      await journal.save(
        label: child,
        birthDate: '2025-01-01',
        precision: 'estimated',
        sex: 'female',
        breed: 'Synthetic',
        notes: '',
        mother: mother,
      );
      await expectLater(journal.sync(child, registration), throwsStateError);
      const owner = {'owner_id': 'SYNTHETIC', 'name': 'Synthetic test'};
      await registration.register(child, owner: owner);
      await expectLater(journal.sync(child, registration), throwsStateError);
      final mapping = await registration.register(mother, owner: owner);
      await expectLater(
        journal.sync(child, registration),
        throwsA(isA<SocketException>()),
      );
      final restarted = FieldStore(root);
      await restarted.initialize();
      final registryAfterRestart = LocalRegistration(
        ProfileCatalog(restarted),
        OfflineQueue(root),
        environment,
        config,
      );
      final reopened = BirthRecords(restarted, 'cattle');
      expect(await reopened.sync(child, registryAfterRestart), 1);
      expect(await reopened.sync(child, registryAfterRestart), 0);
      expect(api.saved, hasLength(1));
      expect(api.sent.last.$1, api.sent.first.$1);
      expect(api.sent.last.$2, api.sent.first.$2);
      expect(api.sent.last.$3, api.sent.first.$3);
      expect(api.sent.first.$3['mother_id'], mapping['animal_id']);
    },
  );

  test('lineage corrections preserve the original and reject cycles', () async {
    final root = await Directory.systemTemp.createTemp('chorvam_birth_');
    try {
      final store = FieldStore(root);
      await store.initialize();
      await store.saveOperator('SYNTHETIC');
      final child =
          (await store.newAnimal('Child', '', DateTime.utc(2025)))['label']
              as String;
      final mother =
          (await store.newAnimal('Mother', '', DateTime.utc(2025)))['label']
              as String;
      final records = BirthRecords(store, 'cattle');
      Future<Map<String, dynamic>> save(
        String label,
        String? parent, {
        String? prior,
      }) => records.save(
        label: label,
        birthDate: '2025-01-01',
        precision: 'estimated',
        sex: 'female',
        breed: 'Synthetic',
        mother: parent,
        expectedPrevious: prior,
        notes: 'Test',
      );
      final first = await save(child, mother);
      await expectLater(save(mother, child), throwsFormatException);
      await expectLater(save(child, null), throwsStateError);
      await save(child, null, prior: first['key'] as String);
      final history = await BirthRecords(
        FieldStore(root),
        'cattle',
      ).history(child);
      expect(history.map((row) => row['mother_label']), [mother, null]);
      expect((await records.latest())[child]?['revision'], 2);
      expect(await fieldLedgerFiles(root), contains('birth.csv'));
      final export = await Directory.systemTemp.createTemp(
        'chorvam_birth_zip_',
      );
      addTearDown(() => export.delete(recursive: true));
      final zip = '${export.path}/birth-backup.zip';
      await createPhoneBackup(root.path, zip);
      final manifest = await verifyPhoneBackup(zip);
      expect(manifest['files'], contains('ledger/birth.csv'));
      expect(
        manifest['files'],
        contains('queue/field-measurement-${first['key']}.json'),
      );
    } finally {
      await root.delete(recursive: true);
    }
  });

  test(
    'growth series uses scale dates and valid AR evidence independently',
    () {
      final profile = LocalProfile(
        {'label': 'L-SYNTHETIC'},
        [],
        [
          {
            'record_type': 'scale_observation',
            'scale_kg': '380',
            'weighed_date': '2026-01-03',
          },
          {
            'record_type': 'weighing',
            'scale_kg': '380',
            'weighed_date': '2026-01-03',
          },
          {
            'record_type': 'repeat_set',
            'valid': true,
            'weights_kg': {'trukhanovsky': '400'},
            'created_at': '2026-01-02T00:00:00Z',
          },
          {
            'record_type': 'repeat_set',
            'valid': false,
            'weights_kg': {'trukhanovsky': '110'},
            'created_at': '2026-01-04T00:00:00Z',
          },
        ],
        [],
      );
      final series = growthSeries(profile);
      expect(series.scale.single.kg, 380);
      expect(series.scale.single.date, DateTime.utc(2026, 1, 3));
      expect(series.estimated.single.kg, 400);
      expect(series.estimated.single.date, DateTime.utc(2026, 1, 2));
    },
  );
}
