import 'sync_gate.dart';
import 'ar_records.dart';
import 'field_store.dart';
import 'local_registration.dart';

/// Local lineage is append-only. A server receipt links the same source to MAA.
class BirthRecords {
  BirthRecords(this.store, this.species);
  final FieldStore store;
  final String species;
  static final _writing = <String>{};
  static final _sending = <String>{};

  Future<List<Map<String, dynamic>>> _load(Set<String> kinds) async =>
      (await store.records(
        'measurement',
        eventTypes: kinds,
      )).where((event) => event['species'] == species).toList();

  Future<List<Map<String, dynamic>>> history(String label) async =>
      (await _load({'birth_event'})).where((e) => e['label'] == label).toList()
        ..sort(
          (a, b) => (a['revision'] as int).compareTo(b['revision'] as int),
        );

  Future<Map<String, Map<String, dynamic>>> latest() async {
    final result = <String, Map<String, dynamic>>{};
    for (final event in await _load({'birth_event'})) {
      final label = event['label'] as String;
      final prior = result[label];
      if (prior == null ||
          (event['revision'] as int) > (prior['revision'] as int)) {
        result[label] = event;
      }
    }
    return result;
  }

  Future<Map<String, dynamic>> save({
    required String label,
    required String birthDate,
    required String precision,
    required String sex,
    required String breed,
    required String notes,
    String? mother,
    String? expectedPrevious,
  }) async {
    final lock = store.root.absolute.path;
    if (!_writing.add(lock)) {
      throw StateError('Another birth record is being saved');
    }
    try {
      try {
        fieldDate(birthDate, DateTime.now());
      } on FormatException {
        throw const FormatException('Invalid birth record');
      }
      if (!{'exact', 'estimated'}.contains(precision) ||
          !{'female', 'male', 'unknown'}.contains(sex) ||
          breed.trim().length > 120 ||
          notes.trim().length > 1000 ||
          RegExp(r'[\x00-\x08\x0b-\x1f]').hasMatch('$breed$notes')) {
        throw const FormatException('Invalid birth record');
      }
      final roster = (await store.records('animal'))
          .where((animal) => animal['species'] == species)
          .map((a) => a['label'])
          .toSet();
      if (!roster.contains(label) ||
          (mother != null && !roster.contains(mother))) {
        throw const FormatException('Choose a saved animal for the mother');
      }
      final current = await latest();
      final previous = current[label];
      if (previous?['key'] != expectedPrevious) {
        throw StateError('Reload the latest birth record before correcting it');
      }
      var ancestor = mother;
      final seen = {label};
      while (ancestor != null) {
        if (!seen.add(ancestor)) {
          throw const FormatException('Mother links cannot form a cycle');
        }
        ancestor = current[ancestor]?['mother_label'] as String?;
      }
      return await ArRecords(store).save('birth_event', {
        'label': label,
        'species': species,
        'birth_date': birthDate,
        'precision': precision,
        'sex': sex,
        'breed': breed.trim(),
        'notes': notes.trim(),
        'mother_label': mother,
        'correction_of': expectedPrevious,
        'revision': (previous?['revision'] as int? ?? 0) + 1,
      });
    } finally {
      _writing.remove(lock);
    }
  }

  Future<int> sync(String label, LocalRegistration registration) =>
      withSyncGate(() => _sync(label, registration));

  Future<int> _sync(String label, LocalRegistration registration) async {
    final lock = '${store.root.absolute.path}:$label';
    if (!_sending.add(lock)) {
      throw StateError('Birth record sync is already running');
    }
    try {
      final mapping = await registration.mapping(label);
      if (mapping == null ||
          mapping['authenticated_operator_id'] != registration.operatorId) {
        throw StateError(
          'Register this animal first with its original operator.',
        );
      }
      final rows = (await _load({
        'birth_sync_intent',
        'birth_sync_receipt',
      })).where((r) => r['label'] == label);
      final intents = {
        for (final r in rows.where(
          (r) => r['record_type'] == 'birth_sync_intent',
        ))
          r['source_key']: r,
      };
      final receipts = {
        for (final r in rows.where(
          (r) => r['record_type'] == 'birth_sync_receipt',
        ))
          r['source_key']: r,
      };
      final journal = ArRecords(store);
      var sent = 0;
      for (final source in await history(label)) {
        final key = source['key'];
        if (source['operator_id'] != registration.operatorId ||
            store.operatorId != registration.operatorId) {
          throw StateError(
            'Saved birth operator differs; keep the original operator.',
          );
        }
        var intent = intents[key];
        if (intent == null) {
          final mother = source['mother_label'] as String?;
          final motherMapping = mother == null
              ? null
              : await registration.mapping(mother);
          if (mother != null &&
              (motherMapping == null ||
                  motherMapping['authenticated_operator_id'] !=
                      registration.operatorId ||
                  motherMapping['species'] != species)) {
            throw StateError(
              'Register the mother before syncing this birth record',
            );
          }
          final parent = source['correction_of'];
          if (parent != null && receipts[parent] == null) {
            throw StateError('Sync the previous birth revision first');
          }
          final body = <String, dynamic>{
            'local_event_key': key,
            for (final field in [
              'birth_date',
              'precision',
              'sex',
              'breed',
              'notes',
            ])
              field: source[field],
            'mother_id': motherMapping?['animal_id'],
            'correction_of': receipts[parent]?['response']['id'],
          };
          intent = await journal.save('birth_sync_intent', {
            'label': label,
            'species': species,
            'source_key': key,
            'body': body,
            'backend': registration.backend,
            'authenticated_operator_id': registration.operatorId,
            'animal_id': mapping['animal_id'],
            'request_key': configDigest({
              'purpose': 'birth_v1',
              'source_key': key,
              'label': label,
            }).substring(0, 32),
          });
        }
        if (intent['backend'] != registration.backend ||
            intent['animal_id'] != mapping['animal_id'] ||
            intent['authenticated_operator_id'] != registration.operatorId) {
          throw const FormatException('Birth sync scope differs');
        }
        if (receipts.containsKey(key)) continue;
        final body = Map<String, dynamic>.from(intent['body'] as Map);
        final response = await registration.environment.api.registryPost(
          '/api/v1/registry/animals/$species/${mapping['animal_id']}/birth',
          body,
          intent['request_key'] as String,
        );
        if (response['id'] is! String ||
            response['animal_id'] != mapping['animal_id'] ||
            response['species'] != species ||
            response['actor_id'] != registration.operatorId ||
            body.entries.any((field) => response[field.key] != field.value)) {
          throw const FormatException(
            'Birth receipt differs from saved intent',
          );
        }
        receipts[key] = await journal.save('birth_sync_receipt', {
          'label': label,
          'species': species,
          'source_key': key,
          'response': response,
          'backend': registration.backend,
          'request_key': intent['request_key'],
        });
        sent++;
      }
      return sent;
    } finally {
      _sending.remove(lock);
    }
  }
}
