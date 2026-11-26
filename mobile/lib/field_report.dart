import 'dart:convert';

import 'advisory_scan.dart';
import 'ar_records.dart';
import 'field_store.dart';

void addQualityReasons(
  Map<String, int> counts,
  Iterable<String> raw, {
  int count = 1,
}) {
  for (final reason in raw) {
    final key = switch (reason) {
      'blur' ||
      'Blurry — hold steady and refocus' => 'Blurry — hold steady and refocus',
      'dark' || 'Too dark — improve lighting' => 'Too dark — improve lighting',
      'bright' ||
      'Too bright — avoid direct glare' => 'Too bright — avoid direct glare',
      'Resolution too low' => reason,
      _ => 'Other quality rejection',
    };
    counts.update(key, (value) => value + count, ifAbsent: () => count);
  }
}

/// Each shutter press has a durable start and at most one completion event.
class CaptureAttempt {
  CaptureAttempt(this.store, this.species, this.mode, this.startedAt)
    : key = randomFieldKey(),
      clock = Stopwatch()..start();
  final FieldStore store;
  final String species;
  final String mode;
  final DateTime startedAt;
  final String key;
  final Stopwatch clock;
  bool finished = false;

  Future<void> begin() async {
    await ArRecords(store).save('capture_attempt', {
      'attempt_key': key,
      'species': species,
      'mode': mode,
      'visit': fieldSession(startedAt.toLocal()),
      'started_at': startedAt.toUtc().toIso8601String(),
    });
  }

  Future<void> complete(
    String outcome, {
    Map<String, int> reasons = const {},
    int seen = 0,
    int analyzed = 0,
    int jpegChecked = 0,
    int acceptedFrames = 0,
    int reviewed = 0,
    int selected = 0,
  }) async {
    if (finished) return;
    finished = true;
    clock.stop();
    await ArRecords(store).save('capture_attempt_result', {
      'attempt_key': key,
      'species': species,
      'outcome': outcome,
      'elapsed_ms': clock.elapsedMilliseconds,
      'qc_reasons': reasons,
      'frames_seen': seen,
      'frames_analyzed': analyzed,
      'jpeg_checked': jpegChecked,
      'frames_qc_passed': acceptedFrames,
      'reviewed': reviewed,
      'selected': selected,
    });
  }
}

class VisitReport {
  VisitReport(this.visit, this.data);
  final String visit;
  final Map<String, dynamic> data;
  List<int> csv() => utf8.encode(
    fieldCsv([
      ['visit', 'metric', 'value'],
      for (final item in data.entries)
        if (item.value is Map)
          for (final nested in (item.value as Map).entries)
            [visit, '${item.key}.${nested.key}', nested.value]
        else
          [visit, item.key, item.value],
    ]),
  );
}

Future<List<VisitReport>> fieldReports(FieldStore store) async {
  final events = await store.records(
    'measurement',
    strict: false,
    eventTypes: {
      'capture_attempt',
      'capture_attempt_result',
      'match_decision',
      'repeat_set',
      'weighing',
    },
  );
  final scans = (await store.records(
    'scan',
    strict: false,
  )).where((s) => s['synthetic_demo'] != true).toList();
  final starts = events.where((e) => e['record_type'] == 'capture_attempt');
  final ends = {
    for (final e in events.where(
      (e) => e['record_type'] == 'capture_attempt_result',
    ))
      e['attempt_key']: e,
  };
  final visits = {for (final e in starts) e['attempt_key']: e['visit']};
  String? day(Object? value) {
    if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(value)) {
      return null;
    }
    return value.substring(0, 10);
  }

  final repeat = {
    for (final e in events.where(
      (e) => e['record_type'] == 'repeat_set' && e['valid'] == true,
    ))
      e['key']: e,
  };
  final weights = events.where(
    (e) => e['record_type'] == 'weighing' && repeat.containsKey(e['set_key']),
  );
  String? scanDay(Map<String, dynamic> row) {
    final provenance = row['capture_provenance'];
    return day(provenance is Map ? visits[provenance['attempt_key']] : null) ??
        day(row['session']);
  }

  final days = <String>{
    ...starts.map((e) => day(e['visit'])).whereType<String>(),
    ...scans.map(scanDay).whereType<String>(),
    ...weights.map((e) => day(e['weighed_date'])).whereType<String>(),
  }.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final visit in days)
      () {
        final byAnimal = <String>{};
        final scoped = scans.where((s) => scanDay(s) == visit).toList();
        final keys = scoped.map((s) => s['request_key']).toSet();
        for (final row in scoped) {
          if (row['label'] is String) byAnimal.add(row['label'] as String);
        }
        final attempts = starts.where((e) => day(e['visit']) == visit).toList();
        final finished = attempts
            .map((e) => ends[e['attempt_key']])
            .whereType<Map<String, dynamic>>()
            .toList();
        final burst = attempts
            .where((e) => e['mode'] == 'burst')
            .map((e) => ends[e['attempt_key']])
            .whereType<Map<String, dynamic>>();
        final reasons = <String, int>{};
        final durations = <String, int>{};
        for (final row in finished) {
          for (final reason in ((row['qc_reasons'] as Map?) ?? {}).entries) {
            if (reason.key is String &&
                reason.value is int &&
                reason.value > 0) {
              addQualityReasons(reasons, [
                reason.key as String,
              ], count: reason.value as int);
            }
          }
          final labels = scoped
              .where((e) {
                final source = e['capture_provenance'];
                return source is Map &&
                    source['attempt_key'] == row['attempt_key'];
              })
              .map((e) => e['label'])
              .whereType<String>()
              .toSet();
          final elapsed = row['elapsed_ms'];
          if (labels.length == 1 && elapsed is int && elapsed >= 0) {
            final label = labels.single;
            durations[label] = (durations[label] ?? 0) + elapsed;
          }
        }
        final trukhanovsky = <double>[];
        final schoorl = <double>[];
        final uniqueWeights = <(Object?, Object?, double)>{};
        for (final row in weights.where(
          (e) => day(e['weighed_date']) == visit,
        )) {
          final matched = repeat[row['set_key']]!;
          if (matched['label'] != row['label'] ||
              matched['species'] != row['species']) {
            continue;
          }
          final scale = double.tryParse('${row['scale_kg']}');
          if (scale == null ||
              !scale.isFinite ||
              scale <= 0 ||
              !uniqueWeights.add((
                row['set_key'],
                row['weighed_date'],
                scale,
              ))) {
            continue;
          }
          final values = matched['weights_kg'];
          if (values is! Map) continue;
          for (final (formula, errors) in [
            ('trukhanovsky', trukhanovsky),
            ('schoorl', schoorl),
          ]) {
            final estimate = double.tryParse('${values[formula]}');
            if (estimate != null && estimate.isFinite && estimate > 0) {
              errors.add((scale - estimate).abs());
            }
          }
        }
        int sum(Iterable<Map<String, dynamic>> rows, String field) =>
            rows.fold(0, (n, row) => n + (row[field] as int? ?? 0));
        return VisitReport(visit, {
          'animals': byAnimal.length,
          'saved_photos': scoped.length,
          'attempts_recorded': attempts.length,
          'attempts_unfinished': attempts.length - finished.length,
          'qc_passed': finished
              .where((e) => (e['frames_qc_passed'] as int? ?? 0) > 0)
              .length,
          'qc_rejected': finished
              .where((e) => e['outcome'] == 'qc_rejected')
              .length,
          'cancelled_or_failed': finished
              .where(
                (e) => e['outcome'] == 'cancelled' || e['outcome'] == 'failed',
              )
              .length,
          'jpeg_checked': sum(finished, 'jpeg_checked'),
          'jpeg_qc_passed': sum(finished, 'frames_qc_passed'),
          'qc_reasons': reasons,
          'timed_animals': durations.length,
          'average_seconds_per_timed_animal': durations.isEmpty
              ? null
              : durations.values.reduce((a, b) => a + b) /
                    1000 /
                    durations.length,
          'burst_frames_seen': sum(burst, 'frames_seen'),
          'burst_frames_analyzed': sum(burst, 'frames_analyzed'),
          'burst_frames_reviewed': sum(burst, 'reviewed'),
          'burst_frames_selected': sum(burst, 'selected'),
          'matching': advisoryReport(
            events
                .where(
                  (e) =>
                      e['record_type'] == 'match_decision' &&
                      keys.contains(e['scan_key']),
                )
                .toList(),
          ),
          'trukhanovsky_pairs': trukhanovsky.length,
          'trukhanovsky_mean_abs_kg': trukhanovsky.isEmpty
              ? null
              : trukhanovsky.reduce((a, b) => a + b) / trukhanovsky.length,
          'schoorl_pairs': schoorl.length,
          'schoorl_mean_abs_kg': schoorl.isEmpty
              ? null
              : schoorl.reduce((a, b) => a + b) / schoorl.length,
        });
      }(),
  ];
}
