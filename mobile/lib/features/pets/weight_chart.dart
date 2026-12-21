import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/format.dart';
import '../../core/models.dart';

/// A small line chart of the weights (oldest → newest), one colour per
/// place, like the web portal's combined graph.
class WeightChart extends StatelessWidget {
  const WeightChart({super.key, required this.weights});
  final List<Weight> weights;

  static const _palette = [
    AppColors.sage,
    AppColors.peachInk,
    AppColors.lavenderInk,
    kSky ? AppColors.mintInk : AppColors.skyInk,
    AppColors.butterInk,
  ];

  @override
  Widget build(BuildContext context) {
    final points = weights.where((w) => w.date != null).toList();
    if (points.length < 2) return const SizedBox.shrink();
    final places = <String>[];
    for (final w in points) {
      if (!places.contains(w.place)) places.add(w.place);
    }
    Color colorOf(String place) =>
        _palette[places.indexOf(place) % _palette.length];
    final theme = Theme.of(context);
    final f = Fmt(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 130,
          width: double.infinity,
          child: CustomPaint(
            painter: _ChartPainter(
              points: points,
              colorOf: colorOf,
              line: theme.colorScheme.outlineVariant,
              label: theme.textTheme.labelSmall!.copyWith(
                color: theme.colorScheme.outline,
              ),
              format: (v) => v.toStringAsFixed(v >= 10 ? 0 : 1),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(f.date(points.first.date), style: theme.textTheme.labelSmall),
            Text(f.date(points.last.date), style: theme.textTheme.labelSmall),
          ],
        ),
        if (places.length > 1) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            children: [
              for (final p in places)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: colorOf(p),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(p, style: theme.textTheme.labelSmall),
                  ],
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.points,
    required this.colorOf,
    required this.line,
    required this.label,
    required this.format,
  });
  final List<Weight> points;
  final Color Function(String) colorOf;
  final Color line;
  final TextStyle label;
  final String Function(double) format;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 32.0;
    final t0 = points.first.date!.millisecondsSinceEpoch.toDouble();
    final t1 = math.max(
      points.last.date!.millisecondsSinceEpoch.toDouble(),
      t0 + 1,
    );
    var lo = points.map((w) => w.kg).reduce(math.min);
    var hi = points.map((w) => w.kg).reduce(math.max);
    final pad = math.max((hi - lo) * 0.15, 0.5);
    lo = math.max(0, lo - pad);
    hi = hi + pad;

    Offset at(Weight w) => Offset(
      left +
          (w.date!.millisecondsSinceEpoch - t0) /
              (t1 - t0) *
              (size.width - left - 8),
      size.height - 8 - (w.kg - lo) / (hi - lo) * (size.height - 16),
    );

    final grid = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (final v in [lo, (lo + hi) / 2, hi]) {
      final y = size.height - 8 - (v - lo) / (hi - lo) * (size.height - 16);
      canvas.drawLine(Offset(left, y), Offset(size.width, y), grid);
      final tp = TextPainter(
        text: TextSpan(text: format(v), style: label),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final p = at(points[i]);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    final area = Path.from(path)
      ..lineTo(at(points.last).dx, size.height - 8)
      ..lineTo(at(points.first).dx, size.height - 8)
      ..close();
    canvas.drawPath(
      area,
      Paint()..color = AppColors.sageTint.withValues(alpha: 0.6),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.sage
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (final w in points) {
      canvas.drawCircle(at(w), 5.5, Paint()..color = Colors.white);
      canvas.drawCircle(at(w), 4, Paint()..color = colorOf(w.place));
    }
  }

  @override
  bool shouldRepaint(covariant _ChartPainter old) => old.points != points;
}
