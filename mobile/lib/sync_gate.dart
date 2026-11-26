import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

const syncChannel = MethodChannel('ai.biolivestock/background_sync');
final _gateKey = Object();

class BackgroundSyncPaused implements Exception {
  const BackgroundSyncPaused();
}

/// The Android worker and foreground share a process gate. A nested call in one
/// operation inherits the lease through its zone; independent calls wait/retry.
Future<T> withSyncGate<T>(Future<T> Function() action) async {
  if (!Platform.isAndroid || Zone.current[_gateKey] == true) return action();
  final acquired = await syncChannel.invokeMethod<bool>('acquire') == true;
  if (!acquired) {
    throw StateError('A foreground or background upload is already running');
  }
  try {
    return await withWorkerLease(action);
  } finally {
    await syncChannel.invokeMethod<void>('release');
  }
}

Future<T> withWorkerLease<T>(Future<T> Function() action) =>
    runZoned(action, zoneValues: {_gateKey: true});
