import 'package:flutter/material.dart';

class WeddingBackground extends StatelessWidget {
  const WeddingBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const ColoredBox(color: Color(0xFFFFFBF7)),
        const CustomPaint(painter: _WeddingPainter()),
        child,
      ],
    );
  }
}

class _WeddingPainter extends CustomPainter {
  const _WeddingPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final green = Paint()..color = const Color(0xFF6E8B59).withOpacity(.17);
    final pink = Paint()..color = const Color(0xFFF49A9E).withOpacity(.18);
    final cream = Paint()..color = const Color(0xFFF2EAD7).withOpacity(.62);

    canvas.drawCircle(Offset(size.width * .05, size.height * .16), size.width * .32, green);
    canvas.drawCircle(Offset(size.width * .94, size.height * .78), size.width * .33, pink);
    canvas.drawCircle(Offset(size.width * .87, size.height * .09), size.width * .13, cream);
    canvas.drawCircle(Offset(size.width * .16, size.height * .9), size.width * .16, cream);

    final checker = Paint()..color = const Color(0xFF6E8B59).withOpacity(.12);
    const cell = 38.0;
    for (double x = -cell; x < size.width + cell; x += cell) {
      final row = ((x / cell).round() & 1);
      if (row == 0) {
        canvas.drawRect(Rect.fromLTWH(x, size.height * .28, cell, cell), checker);
      } else {
        canvas.drawRect(Rect.fromLTWH(x, size.height * .28 + cell, cell, cell), checker);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
