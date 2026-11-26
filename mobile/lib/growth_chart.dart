import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'local_profiles.dart';
import 'localization.dart';

class GrowthPoint {
  const GrowthPoint(this.date, this.kg);
  final DateTime date;
  final double kg;
}

({List<GrowthPoint> scale, List<GrowthPoint> estimated}) growthSeries(
  LocalProfile profile,
) {
  final scale = <GrowthPoint>[];
  final estimated = <GrowthPoint>[];
  final seenScale = <(DateTime, double)>{};
  for (final row in profile.measurements) {
    final type = row['record_type'];
    if (type == 'weighing' || type == 'scale_observation') {
      final kg = double.tryParse('${row['scale_kg']}');
      final date = DateTime.tryParse('${row['weighed_date']}T00:00:00Z');
      if (kg != null &&
          kg.isFinite &&
          kg > 0 &&
          date != null &&
          seenScale.add((date, kg))) {
        scale.add(GrowthPoint(date, kg));
      }
    } else if (type == 'repeat_set' && row['valid'] == true) {
      final kg = double.tryParse(
        '${(row['weights_kg'] as Map?)?['trukhanovsky']}',
      );
      final date = DateTime.tryParse('${row['created_at']}')?.toUtc();
      if (kg != null && kg.isFinite && kg > 0 && date != null) {
        estimated.add(GrowthPoint(date, kg));
      }
    }
  }
  for (final series in [scale, estimated]) {
    series.sort((a, b) => a.date.compareTo(b.date));
  }
  return (scale: scale, estimated: estimated);
}

class GrowthChart extends StatelessWidget {
  const GrowthChart({super.key, required this.profile});
  final LocalProfile profile;
  static const scaleColor = Color(0xff156747);
  static const estimatedColor = Color(0xff774d21);

  @override
  Widget build(BuildContext context) {
    final series = growthSeries(profile);
    if (series.scale.isEmpty && series.estimated.isEmpty) {
      return const FieldText(UiText('No saved weight yet'));
    }
    final all = [...series.scale, ...series.estimated]
      ..sort((a, b) => a.date.compareTo(b.date));
    String day(DateTime date) => date.toIso8601String().substring(0, 10);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FieldText(UiText('Weight over time')),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            if (series.scale.isNotEmpty)
              const FieldText(
                UiText('● Scale weight'),
                style: TextStyle(color: scaleColor),
              ),
            if (series.estimated.isNotEmpty)
              const FieldText(
                UiText('◆ AR estimate (Trukhanovsky)'),
                style: TextStyle(color: estimatedColor),
              ),
          ],
        ),
        SizedBox(
          height: 128,
          width: double.infinity,
          child: ExcludeSemantics(
            child: CustomPaint(
              painter: _GrowthPainter(series.scale, series.estimated),
            ),
          ),
        ),
        Text('${day(all.first.date)} – ${day(all.last.date)}'),
        if (series.scale.isNotEmpty)
          FieldText(
            UiText('Latest scale: {0} kg · {1}', [
              series.scale.last.kg.toStringAsFixed(1),
              day(series.scale.last.date),
            ]),
          ),
        if (series.estimated.isNotEmpty)
          FieldText(
            UiText('Latest AR estimate: {0} kg · {1}', [
              series.estimated.last.kg.toStringAsFixed(1),
              day(series.estimated.last.date),
            ]),
          ),
      ],
    );
  }
}

class _GrowthPainter extends CustomPainter {
  _GrowthPainter(this.scale, this.estimated);
  final List<GrowthPoint> scale;
  final List<GrowthPoint> estimated;

  @override
  void paint(Canvas canvas, Size size) {
    final all = [...scale, ...estimated];
    final low = all.map((p) => p.kg).reduce(math.min);
    final high = all.map((p) => p.kg).reduce(math.max);
    final start = all
        .map((p) => p.date.millisecondsSinceEpoch)
        .reduce(math.min);
    final end = all.map((p) => p.date.millisecondsSinceEpoch).reduce(math.max);
    final area = (Offset.zero & size).deflate(8);
    final grid = Paint()..color = const Color(0xffc8d0c9);
    for (var i = 0; i <= 4; i++) {
      final y = area.top + area.height * i / 4;
      canvas.drawLine(Offset(area.left, y), Offset(area.right, y), grid);
    }
    Offset at(GrowthPoint point) => Offset(
      end == start
          ? area.center.dx
          : area.left +
                area.width *
                    (point.date.millisecondsSinceEpoch - start) /
                    (end - start),
      high == low
          ? area.center.dy
          : area.bottom - area.height * (point.kg - low) / (high - low),
    );
    void draw(List<GrowthPoint> series, Color color, bool diamond) {
      final brush = Paint()
        ..color = color
        ..strokeWidth = 2.5;
      Offset? previous;
      for (final point in series) {
        final p = at(point);
        if (previous != null) canvas.drawLine(previous, p, brush);
        if (diamond) {
          canvas.drawPath(
            Path()
              ..moveTo(p.dx, p.dy - 5)
              ..lineTo(p.dx + 5, p.dy)
              ..lineTo(p.dx, p.dy + 5)
              ..lineTo(p.dx - 5, p.dy)
              ..close(),
            brush,
          );
        } else {
          canvas.drawCircle(p, 4, brush);
        }
        previous = p;
      }
    }

    draw(scale, GrowthChart.scaleColor, false);
    draw(estimated, GrowthChart.estimatedColor, true);
  }

  @override
  bool shouldRepaint(_GrowthPainter oldDelegate) =>
      oldDelegate.scale != scale || oldDelegate.estimated != estimated;
}
