import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';

/// Mercan köşeli tarama çerçevesi ve ortasında yatay tarama çizgisi.
/// Çizgi sabittir (sonsuz animasyon yok).
class ScannerFrame extends StatelessWidget {
  const ScannerFrame({super.key, this.size = 240});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: const CustomPaint(painter: _FramePainter()),
    );
  }
}

class _FramePainter extends CustomPainter {
  const _FramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final corner = size.width * 0.2;
    const radius = 14.0;
    final paint = Paint()
      ..color = AppColors.secondary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    final w = size.width;
    final h = size.height;
    // Her köşe: kısa yatay + yay + kısa dikey.
    final paths = [
      Path()
        ..moveTo(0, corner)
        ..lineTo(0, radius)
        ..arcToPoint(
          const Offset(radius, 0),
          radius: const Radius.circular(radius),
        )
        ..lineTo(corner, 0),
      Path()
        ..moveTo(w - corner, 0)
        ..lineTo(w - radius, 0)
        ..arcToPoint(Offset(w, radius), radius: const Radius.circular(radius))
        ..lineTo(w, corner),
      Path()
        ..moveTo(w, h - corner)
        ..lineTo(w, h - radius)
        ..arcToPoint(
          Offset(w - radius, h),
          radius: const Radius.circular(radius),
        )
        ..lineTo(w - corner, h),
      Path()
        ..moveTo(corner, h)
        ..lineTo(radius, h)
        ..arcToPoint(
          Offset(0, h - radius),
          radius: const Radius.circular(radius),
        )
        ..lineTo(0, h - corner),
    ];
    for (final path in paths) {
      canvas.drawPath(path, paint);
    }

    final line = Paint()
      ..color = AppColors.secondary
      ..strokeWidth = 2;
    final inset = w * 0.08;
    canvas.drawLine(Offset(inset, h / 2), Offset(w - inset, h / 2), line);
  }

  @override
  bool shouldRepaint(_FramePainter oldDelegate) => false;
}
