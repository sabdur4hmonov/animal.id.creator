import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_client.dart';
import 'app_mode.dart';
import 'birth_records.dart';
import 'bundled_configs.dart';
import 'capture_environment.dart';
import 'field_store.dart';
import 'health_records.dart';
import 'local_profiles.dart';
import 'local_registration.dart';
import 'ownership_records.dart';
import 'registry_journal.dart';
import 'sync_gate.dart';

class BackgroundSyncResult {
  const BackgroundSyncResult(this.errors, this.retry);
  final int errors;
  final bool retry;
}

bool syncShouldRetry(Object error) {
  if (error is ApiError) return error.status >= 500 || error.status == 429;
  if (error is RegistryApiError) {
    return error.status >= 500 || error.status == 429;
  }
  return error is BackgroundSyncPaused ||
      error is SocketException ||
      error is TimeoutException ||
      error is http.ClientException;
}

/// The worker reuses the same permanent-ID receipts and explicit user mappings.
/// It has no call path to registration or MAA allocation.
Future<BackgroundSyncResult> runBackgroundSync(
  CaptureEnvironment environment, {
  required Future<bool> Function() allowed,
}) async {
  if (runtimeMode.demo || !environment.api.hasCredentials || !await allowed()) {
    return const BackgroundSyncResult(0, false);
  }
  final queue = await environment.openQueue();
  final store = FieldStore(queue.root);
  await store.initialize();
  if (store.operatorId != environment.operatorId) {
    return const BackgroundSyncResult(0, false);
  }
  final catalog = ProfileCatalog(store);
  await catalog.refresh();
  final enabled = await bundledSpecies();
  final speciesNames = enabled.map((species) => species.species.name).toSet();
  var errors = 0;
  var retry = false;
  // Stop between operations so scheduled work can yield on constraint changes.
  final deadline = DateTime.now().add(const Duration(minutes: 5));
  Future<bool> attempt(Future<Object?> Function() action) async {
    if (DateTime.now().isAfter(deadline) || !await allowed()) {
      retry = true;
      return false;
    }
    try {
      await action();
    } catch (error) {
      errors++;
      retry = syncShouldRetry(error);
    }
    return !retry;
  }

  for (final species in enabled) {
    final config = await bundledConfig(
      'business_configs-${species.species.name}.yaml',
    );
    final registry = LocalRegistration(catalog, queue, environment, config);
    if (!registry.configured) continue;
    final health = HealthRecords(store, config);
    final ownership = OwnershipRecords(store, config, registry);
    final birth = BirthRecords(store, species.species.name);
    for (final profile in catalog.profiles) {
      if (profile.animal['species'] != species.species.name) continue;
      final mapping = await registry.mapping(profile.id);
      if (mapping == null ||
          mapping['authenticated_operator_id'] != environment.operatorId) {
        continue;
      }
      for (final action in <Future<Object?> Function()>[
        () async {
          await registry.uploadPhotos(profile.id);
          return null;
        },
        () => health.sync(profile.id, registry),
        () => ownership.sync(profile.id),
        () => birth.sync(profile.id, registry),
      ]) {
        if (!await attempt(action)) return BackgroundSyncResult(errors, retry);
      }
    }
  }
  // The older collection screen has its own queue. Only an existing receipt
  // in this backend/operator scope can authorize those uploads. Mapped photo
  // derivatives have already been handled above.
  final receiptJournal = RegistryJournal(
    queue.root,
    environment.backend,
    environment.operatorId,
  );
  final issued = {
    for (final row in await receiptJournal.issued())
      (row['species'], row['animal_id']),
  };
  final derived = {
    for (final row in await store.records(
      'measurement',
      eventTypes: {'registered_upload'},
    ))
      row['upload_key'],
  };
  final pending = await queue.pending(
    environment.backend,
    environment.operatorId,
    reportScopeMismatch: false,
  );
  errors += queue.issues.length;
  for (final entry in pending) {
    final species = entry.metadata['species'];
    final label = entry.metadata['animal_id'];
    if (derived.contains(entry.key) ||
        !speciesNames.contains(species) ||
        !issued.contains((species, label))) {
      continue;
    }
    if (!await attempt(() => queue.uploadOne(entry, environment.api.upload))) {
      return BackgroundSyncResult(errors, retry);
    }
  }
  return BackgroundSyncResult(errors, retry);
}
