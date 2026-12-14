import 'dart:math' as math;

import 'package:esp32_audio_app/models/speaker_models.dart';
import 'package:esp32_audio_app/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Bespoke Braun / Teenage Engineering inspired acoustic dial & platter
/// echoing the ESP32-C3 hardware deck and KY-040 rotary encoder.
class HiFiSpeakerVisual extends StatelessWidget {
  const HiFiSpeakerVisual({
    super.key,
    required this.source,
    required this.isPlaying,
    required this.volume,
    required this.isMuted,
    this.size = 240,
  });

  final AudioSourceMode source;
  final bool isPlaying;
  final int volume;
  final bool isMuted;
  final double size;

  @override
  Widget build(BuildContext context) {
    final effectiveVol = isMuted ? 0.0 : (volume.clamp(0, 100) / 100.0);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: effectiveVol),
      duration: const Duration(milliseconds: 200),
      curve: const Cubic(0.22, 1, 0.36, 1),
      builder: (context, animatedVol, _) {
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.bgWell,
            borderRadius: BorderRadius.circular(24),
          ),
          child: CustomPaint(
            painter: _HiFiDeckPainter(
              source: source,
              isPlaying: isPlaying,
              volumeFraction: animatedVol,
            ),
          ),
        );
      },
    );
  }
}

class _HiFiDeckPainter extends CustomPainter {
  const _HiFiDeckPainter({
    required this.source,
    required this.isPlaying,
    required this.volumeFraction,
  });

  final AudioSourceMode source;
  final bool isPlaying;
  final double volumeFraction;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = math.min(size.width, size.height) * 0.41;

    // 1. Machined outer aluminum platter disc
    final platterPaint = Paint()
      ..color = AppColors.bgSurface
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, outerR, platterPaint);

    final rimPaint = Paint()
      ..color = AppColors.hairline
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(center, outerR, rimPaint);

    // 2. Precision radial index ticks (echoing KY-040 rotary encoder)
    const tickCount = 36;
    const startAngle = math.pi * 0.75;
    const sweepTotal = math.pi * 1.5;

    for (var i = 0; i <= tickCount; i++) {
      final t = i / tickCount;
      final angle = startAngle + t * sweepTotal;
      final isMajor = i % 6 == 0;
      final tickInner = outerR - (isMajor ? 10 : 6);
      final tickOuter = outerR - 2;
      final p1 = Offset(
        center.dx + math.cos(angle) * tickInner,
        center.dy + math.sin(angle) * tickInner,
      );
      final p2 = Offset(
        center.dx + math.cos(angle) * tickOuter,
        center.dy + math.sin(angle) * tickOuter,
      );
      final isLit = t <= volumeFraction && volumeFraction > 0;
      final tickPaint = Paint()
        ..color = isLit
            ? AppColors.accent
            : (isMajor ? AppColors.inkMuted : AppColors.hairline)
        ..strokeWidth = isMajor ? 1.6 : 1.0
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(p1, p2, tickPaint);
    }

    // 3. Mode-specific precision inner geometry
    if (source == AudioSourceMode.sd) {
      // Concentric vinyl / SD platter acoustic grooves
      final groovePaint = Paint()
        ..color = AppColors.hairline
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke;
      for (final factor in [0.74, 0.62, 0.50, 0.38]) {
        canvas.drawCircle(center, outerR * factor, groovePaint);
      }
    } else if (source == AudioSourceMode.radio) {
      // Braun-inspired clean tuner dial arcs
      final dialTrack = Paint()
        ..color = AppColors.bgWell
        ..strokeWidth = 4.0
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      final dialRect = Rect.fromCircle(center: center, radius: outerR * 0.62);
      canvas.drawArc(dialRect, startAngle, sweepTotal, false, dialTrack);

      final activeSweep = sweepTotal * volumeFraction;
      if (activeSweep > 0.01) {
        final activePaint = Paint()
          ..color = AppColors.accent
          ..strokeWidth = 4.0
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        canvas.drawArc(dialRect, startAngle, activeSweep, false, activePaint);
      }

      final innerRing = Paint()
        ..color = AppColors.hairline
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke;
      canvas.drawCircle(center, outerR * 0.42, innerRing);
    } else {
      // Bluetooth relay acoustic wave arcs
      for (final factor in [0.68, 0.50]) {
        final wavePaint = Paint()
          ..color = isPlaying
              ? AppColors.accent.alphaPct(0.45)
              : AppColors.hairline
          ..strokeWidth = 1.5
          ..style = PaintingStyle.stroke;
        final rect = Rect.fromCircle(center: center, radius: outerR * factor);
        canvas.drawArc(rect, -math.pi * 0.3, math.pi * 0.6, false, wavePaint);
        canvas.drawArc(rect, math.pi * 0.7, math.pi * 0.6, false, wavePaint);
      }
    }

    // 4. Center machined graphite cap & vermilion signal spindle
    final hubPaint = Paint()
      ..color = AppColors.inkPrimary
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, outerR * 0.22, hubPaint);

    final spindlePaint = Paint()
      ..color = isPlaying ? AppColors.accent : AppColors.bgSurface
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, outerR * 0.075, spindlePaint);

    // 5. Volume indicator needle notch on hub
    final needleAngle = startAngle + sweepTotal * volumeFraction;
    final nStart = Offset(
      center.dx + math.cos(needleAngle) * (outerR * 0.12),
      center.dy + math.sin(needleAngle) * (outerR * 0.12),
    );
    final nEnd = Offset(
      center.dx + math.cos(needleAngle) * (outerR * 0.21),
      center.dy + math.sin(needleAngle) * (outerR * 0.21),
    );
    canvas.drawLine(
      nStart,
      nEnd,
      Paint()
        ..color = AppColors.accent
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _HiFiDeckPainter oldDelegate) {
    return oldDelegate.source != source ||
        oldDelegate.isPlaying != isPlaying ||
        oldDelegate.volumeFraction != volumeFraction;
  }
}
