import 'package:flutter/material.dart';

import 'app_theme.dart';

class StudyLogoMark extends StatelessWidget {
  const StudyLogoMark({super.key, this.size = 28});
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _StudyLogoPainter(),
      );
}

class _StudyLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 48;
    canvas.save();
    canvas.scale(scale);
    final blue = Paint()..color = AppColors.blue;
    final navy = Paint()..color = AppColors.navy;
    final yellow = Paint()..color = AppColors.yellow;
    final white = Paint()..color = AppColors.text;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(5, 5, 38, 38),
        const Radius.circular(11),
      ),
      blue,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(12, 13, 10, 22),
        const Radius.circular(2),
      ),
      yellow,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(26, 13, 10, 22),
        const Radius.circular(2),
      ),
      white,
    );
    canvas.drawRect(const Rect.fromLTWH(23, 12, 2, 24), navy);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
