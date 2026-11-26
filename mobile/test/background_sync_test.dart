import 'dart:io';

import 'package:biolivestock_capture/api_client.dart';
import 'package:biolivestock_capture/background_sync.dart';
import 'package:biolivestock_capture/bundled_configs.dart';
import 'package:biolivestock_capture/capture_environment.dart';
import 'package:biolivestock_capture/field_store.dart';
import 'package:biolivestock_capture/local_profiles.dart';
import 'package:biolivestock_capture/local_registration.dart';
import 'package:biolivestock_capture/offline_queue.dart';
import 'package:flutter_test/flutter_test.dart';

import 'local_registration_test.dart' show RegistrationFake;

class _UploadApi extends RegistrationFake {
  bool conflict = false;
  @override
  Future<Map<String, dynamic>> upload(
    String path,
    Map<String, dynamic> metadata,
    String key,
  ) {
    if (conflict) {
      uploadCalls++;
      throw const ApiError(409, 'Synthetic upload conflict');
    }
    return super.upload(path, metadata, key);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'background resumes an immutable upload after lost reply and leaves L-only IDs untouched',
    () async {
      final directory = await Directory.systemTemp.createTemp('chorvam_sync_');
      try {
        final store = FieldStore(directory),
            queue = OfflineQueue(directory),
            api = _UploadApi();
        await store.initialize();
        await store.saveOperator('TEST-OP');
        final known = await store.newAnimal(
          'Known',
          '',
          DateTime.utc(2026, 11, 1),
        );
        final provisional = await store.newAnimal(
          'Local only',
          '',
          DateTime.utc(2026, 11, 1),
        );
        final catalog = ProfileCatalog(store);
        await catalog.refresh();
        final environment = CaptureEnvironment(
          api: api,
          backend: 'http://fixture.invalid',
          operatorId: 'TEST-OP',
          openQueue: () async => OfflineQueue(directory),
          openCamera: () async => throw StateError('Unused'),
          gps: () async => null,
          deviceSignals: () async => {},
          quality: (_, _) async => throw StateError('Unused'),
          exportDirectory: () async => directory,
          share: (_, _) async {},
        );
        final registry = LocalRegistration(
          catalog,
          queue,
          environment,
          await bundledConfig('business_configs-cattle.yaml'),
        );
        await registry.register(
          known['label'] as String,
          owner: {'owner_id': 'SYNTHETIC', 'name': 'Synthetic owner'},
        );
        for (final animal in [known, provisional]) {
          final source = await File(
            '${directory.path}/source-${animal['key']}.jpg',
          ).writeAsBytes([1, 2, 3, 4]);
          final capture = await queue.enqueue(
            source.path,
            {
              'animal_id': animal['label'],
              'species': 'cattle',
              'operator_id': 'TEST-OP',
              'timestamp': '2026-11-01T00:00:00Z',
              'gps': null,
            },
            {'blur_variance': 200, 'brightness': 128, 'reasons': []},
            provisionalBackend,
          );
          await store.recordScan(capture, animal, 'front1', '2026-11-01-V1', {
            'species': 'cattle',
          });
        }
        final offline = await runBackgroundSync(
          environment,
          allowed: () async => false,
        );
        expect(offline.errors, 0);
        expect(api.uploadCalls, 0);
        api.loseUpload = true;
        final lost = await runBackgroundSync(
          environment,
          allowed: () async => true,
        );
        expect((lost.errors, lost.retry), (1, true));
        final next = await runBackgroundSync(
          environment,
          allowed: () async => true,
        );
        expect((next.errors, next.retry), (0, false));
        await runBackgroundSync(environment, allowed: () async => true);
        expect(api.uploadCalls, 2);
        expect(api.uploads, hasLength(1));
        expect(await registry.mapping(provisional['label'] as String), isNull);
        final permanent = (await registry.mapping(
          known['label'] as String,
        ))!['animal_id'];
        final legacy = await queue.enqueue(
          '${directory.path}/source-${known['key']}.jpg',
          {
            'animal_id': permanent,
            'species': 'cattle',
            'operator_id': 'TEST-OP',
            'timestamp': '2026-11-02T00:00:00Z',
            'gps': null,
          },
          {'blur_variance': 200, 'brightness': 128, 'reasons': []},
          environment.backend,
        );
        api.conflict = true;
        final conflict = await runBackgroundSync(
          environment,
          allowed: () async => true,
        );
        expect((conflict.errors, conflict.retry), (1, false));
        expect(api.uploadCalls, 3);
        expect(await queue.acknowledged(legacy), isFalse);
        expect(await File(legacy.imagePath).exists(), isTrue);
      } finally {
        await directory.delete(recursive: true);
      }
    },
  );

  test('conflicts stop automatic retries and transport failures can retry', () {
    expect(
      syncShouldRetry(const RegistryApiError(409, 'Version changed')),
      isFalse,
    );
    expect(syncShouldRetry(const ApiError(422, 'Rejected')), isFalse);
    expect(syncShouldRetry(const ApiError(503, 'Unavailable')), isTrue);
    expect(syncShouldRetry(const SocketException('Offline')), isTrue);
  });
}
