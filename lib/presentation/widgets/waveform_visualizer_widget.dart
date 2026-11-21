import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/entities/waveform_entity.dart';

class WaveformVisualizerWidget extends StatelessWidget {
  const WaveformVisualizerWidget({
    super.key,
    required this.waveform,
    required this.duration,
    required this.currentPosition,
    required this.color,
    this.height = 72,
  });

  final WaveformEntity? waveform;
  final Duration duration;
  final Duration currentPosition;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _WaveformPainter(
          waveform: waveform,
          duration: duration,
          currentPosition: currentPosition,
          color: color,
        ),
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  _WaveformPainter({
    required this.waveform,
    required this.duration,
    required this.currentPosition,
    required this.color,
  });

  final WaveformEntity? waveform;
  final Duration duration;
  final Duration currentPosition;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final double midY = size.height / 2;
    final List<double> peaks = waveform?.peakHeights ?? <double>[];

    final Paint barPaint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    if (peaks.isEmpty || size.width <= 0) {
      return;
    }

    final int count = peaks.length;
    final double gap = 1.5;
    final double usableWidth = size.width - gap * count;
    final double barWidth = usableWidth / count;

    for (int i = 0; i < count; i++) {
      final double normalized = peaks[i].clamp(0.0, 1.0);
      final double barHeight = math.max(2.0, normalized * size.height * 0.9);
      final double left = i * (barWidth + gap);
      canvas.drawLine(
        Offset(left + barWidth / 2, midY - barHeight / 2),
        Offset(left + barWidth / 2, midY + barHeight / 2),
        barPaint,
      );
    }

    final int totalMs = duration.inMilliseconds;
    if (totalMs > 0) {
      final double progress = (currentPosition.inMilliseconds / totalMs).clamp(
        0.0,
        1.0,
      );
      final double playheadX = progress * size.width;

      final Paint playheadPaint = Paint()
        ..color = Colors.red
        ..strokeWidth = 2.0;
      canvas.drawLine(
        Offset(playheadX, 0),
        Offset(playheadX, size.height),
        playheadPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_WaveformPainter oldDelegate) {
    return oldDelegate.waveform != waveform ||
        oldDelegate.duration != duration ||
        oldDelegate.currentPosition != currentPosition ||
        oldDelegate.color != color;
  }
}
