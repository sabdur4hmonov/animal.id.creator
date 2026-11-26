import 'dart:io';

import 'package:biolivestock_capture/api_client.dart';
import 'package:biolivestock_capture/background_sync.dart';
import 'package:biolivestock_capture/sync_gate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('a network change after health stops the JPEG request', () async {
    final directory = await Directory.systemTemp.createTemp('chorvam_network_');
    addTearDown(() => directory.delete(recursive: true));
    final file = await File('${directory.path}/synthetic.jpg')
        .writeAsBytes([1, 2, 3]);
    final requests = <String>[];
    var guardCalls = 0;
    final api = ApiClient(
      baseUrl: 'http://fixture.invalid',
      token: 'fixture-key',
      networkGuard: () async {
        if (++guardCalls == 2) throw const BackgroundSyncPaused();
      },
      client: MockClient((request) async {
        requests.add('${request.method} ${request.url.path}');
        return http.Response(
          '{"capabilities":{"idempotent_capture_uploads":true}}',
          200,
        );
      }),
    );
    addTearDown(api.close);
    await expectLater(
      api.upload(file.path, const {
        'animal_id': 'MAA00000001',
      }, 'fixture-idempotency'),
      throwsA(isA<BackgroundSyncPaused>()),
    );
    expect(requests, ['GET /health']);
    expect(await file.readAsBytes(), [1, 2, 3]);
    expect(syncShouldRetry(const BackgroundSyncPaused()), isTrue);
  });
}
