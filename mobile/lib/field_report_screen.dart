import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'capture_environment.dart';
import 'field_report.dart';
import 'field_store.dart';
import 'localization.dart';

class FieldReportScreen extends StatefulWidget {
  const FieldReportScreen({
    super.key,
    required this.store,
    required this.environment,
  });
  const FieldReportScreen.demo({super.key}) : store = null, environment = null;
  final FieldStore? store;
  final CaptureEnvironment? environment;

  @override
  State<FieldReportScreen> createState() => _FieldReportScreenState();
}

class _FieldReportScreenState extends State<FieldReportScreen> {
  late final reports = fieldReports(widget.store!);
  String? day;
  bool sharing = false;
  UiText? error;

  List<UiText> _lines(VisitReport report) {
    final data = report.data;
    final match = data['matching'] as Map;
    final reasons = data['qc_reasons'] as Map;
    return [
      UiText('Animals with saved photos: {0} · photos: {1}', [
        data['animals'],
        data['saved_photos'],
      ]),
      UiText('Recorded capture attempts: {0} · unfinished: {1}', [
        data['attempts_recorded'],
        data['attempts_unfinished'],
      ]),
      UiText('Attempts with a quality pass: {0} · rejected by quality: {1}', [
        data['qc_passed'],
        data['qc_rejected'],
      ]),
      UiText('Cancelled or interrupted attempts: {0}', [
        data['cancelled_or_failed'],
      ]),
      UiText('JPEG quality checks passed: {0}/{1}', [
        data['jpeg_qc_passed'],
        data['jpeg_checked'],
      ]),
      for (final row in reasons.entries)
        UiText('Capture rejection reason: {0} · {1}', [
          qualityReason(row.key as String),
          row.value,
        ]),
      if (data['average_seconds_per_timed_animal'] != null)
        UiText('Capture time per timed animal: {0}s · animals: {1}', [
          (data['average_seconds_per_timed_animal'] as double).toStringAsFixed(
            1,
          ),
          data['timed_animals'],
        ])
      else
        const UiText('No capture timing data'),
      UiText(
        'Burst frames: {0} seen · {1} checked · {2} reviewed · {3} selected',
        [
          data['burst_frames_seen'],
          data['burst_frames_analyzed'],
          data['burst_frames_reviewed'],
          data['burst_frames_selected'],
        ],
      ),
      UiText('Repeat scans with correct warning: {0}/{1}', [
        match['repeat_found'],
        match['repeat_total'],
      ]),
      UiText('Repeat scans missed: {0}/{1}', [
        match['repeat_missed'],
        match['repeat_total'],
      ]),
      UiText('Warnings on confirmed new animals: {0}/{1}', [
        match['new_warned'],
        match['new_total'],
      ]),
      for (final (id, name) in [
        ('trukhanovsky', 'Trukhanovsky'),
        ('schoorl', 'Schoorl'),
      ])
        if (data['${id}_mean_abs_kg'] case final double difference)
          UiText('{0} average absolute scale difference: {1} kg · pairs: {2}', [
            name,
            difference.toStringAsFixed(1),
            data['${id}_pairs'],
          ]),
      if (data['trukhanovsky_pairs'] == 0 && data['schoorl_pairs'] == 0)
        const UiText('No paired scale and AR data'),
      const UiText(
        'Counts use your confirmations; they are not accuracy guarantees.',
      ),
    ];
  }

  Future<List<int>> _png(List<String> lines) async {
    const width = 840.0;
    final paragraphs = <TextPainter>[];
    for (var i = 0; i < lines.length; i++) {
      final painter = TextPainter(
        text: TextSpan(
          text: lines[i],
          style: TextStyle(
            color: const Color(0xff173d2b),
            fontSize: i == 0 ? 36 : 23,
            fontWeight: i == 0 ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: width - 64);
      paragraphs.add(painter);
    }
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawColor(const Color(0xfffaf8f0), BlendMode.src);
    double y = 32;
    for (final paragraph in paragraphs) {
      paragraph.paint(canvas, Offset(32, y));
      y += paragraph.height + 18;
      paragraph.dispose();
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(width.toInt(), (y + 18).ceil());
    try {
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
    } finally {
      image.dispose();
      picture.dispose();
    }
  }

  Future<void> _share(VisitReport report, String extension) async {
    final local = FieldLocalizations.of(context);
    final render = context.findRenderObject() as RenderBox;
    final anchor = render.localToGlobal(Offset.zero) & render.size;
    final title = local.resolve(const UiText('Field report'));
    final lines = [title, report.visit, ..._lines(report).map(local.resolve)];
    setState(() {
      sharing = true;
      error = null;
    });
    try {
      final environment = widget.environment!;
      final root = await environment.exportDirectory();
      await root.create(recursive: true);
      final file = File(
        '${root.path}/chorvam-report-${report.visit}-${randomFieldKey()}.$extension',
      );
      await file.create(exclusive: true);
      await file.writeAsBytes(
        extension == 'png' ? await _png(lines) : report.csv(),
        flush: true,
      );
      await environment.share(file, anchor);
    } catch (problem) {
      error = UiText('Action failed: {0}', [userError(problem)]);
    } finally {
      if (mounted) setState(() => sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const FieldText(UiText('Field report')),
      toolbarHeight: 92,
    ),
    body: widget.store == null
        ? const Center(child: FieldText(UiText('No field report data')))
        : FutureBuilder<List<VisitReport>>(
            future: reports,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    FieldText(
                      UiText('Action failed: {0}', [
                        userError(snapshot.error!),
                      ]),
                    ),
                  ],
                );
              }
              final data = snapshot.data;
              if (data == null) {
                return const Center(child: CircularProgressIndicator());
              }
              if (data.isEmpty) {
                return const Center(
                  child: FieldText(UiText('No field report data')),
                );
              }
              final report = data.firstWhere(
                (r) => r.visit == day,
                orElse: () => data.first,
              );
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: report.visit,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: const UiText('Visit date').resolve(context),
                    ),
                    items: [
                      for (final item in data)
                        DropdownMenuItem(
                          value: item.visit,
                          child: Text(item.visit),
                        ),
                    ],
                    onChanged: (v) => setState(() => day = v),
                  ),
                  const SizedBox(height: 12),
                  for (final line in _lines(report))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: FieldText(line),
                    ),
                  if (error != null) FieldText(error!),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      FilledButton(
                        onPressed: sharing ? null : () => _share(report, 'csv'),
                        child: const FieldText(UiText('Share report CSV')),
                      ),
                      OutlinedButton(
                        onPressed: sharing ? null : () => _share(report, 'png'),
                        child: const FieldText(UiText('Share report PNG')),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
  );
}
