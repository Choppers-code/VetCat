import 'package:flutter/material.dart';

import 'tokens.dart';

/// Ilustraciones propias de VetCat, sobre una malla de 120×120. Son
/// decorativas: los lectores de pantalla las omiten.
class VetcatPerro extends StatelessWidget {
  const VetcatPerro({required this.tamano, super.key});

  final double tamano;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(tamano), painter: const _Perro()),
  );
}

class VetcatGato extends StatelessWidget {
  const VetcatGato({required this.tamano, super.key});

  final double tamano;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(tamano), painter: const _Gato()),
  );
}

Paint _relleno(Color color) => Paint()..color = color;

Paint _trazo(Color color, double grosor) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeWidth = grosor;

Rect _ovalo(double x, double y, double rx, double ry) =>
    Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2);

class _Perro extends CustomPainter {
  const _Perro();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120);
    const tinta = VetcatIlustracion.tinta;

    final cuerpo = Path()
      ..moveTo(26, 120)
      ..relativeCubicTo(0, -26, 15, -40, 34, -40)
      ..relativeCubicTo(19, 0, 34, 14, 34, 40)
      ..close();
    final pecho = Path()
      ..moveTo(45, 120)
      ..relativeCubicTo(0, -17, 6, -28, 15, -28)
      ..relativeCubicTo(9, 0, 15, 11, 15, 28)
      ..close();
    final orejas = Path()
      ..moveTo(33, 30)
      ..cubicTo(18, 28, 9, 45, 12, 66)
      ..relativeCubicTo(2, 13, 14, 14, 20, 3)
      ..relativeCubicTo(4, -9, 5, -22, 1, -39)
      ..close()
      ..moveTo(87, 30)
      ..relativeCubicTo(15, -2, 24, 15, 21, 36)
      ..relativeCubicTo(-2, 13, -14, 14, -20, 3)
      ..relativeCubicTo(-4, -9, -5, -22, -1, -39)
      ..close();
    final collar = Path()
      ..moveTo(38, 86)
      ..relativeQuadraticBezierTo(22, 12, 44, 0)
      ..relativeLineTo(-2, 8)
      ..relativeQuadraticBezierTo(-20, 10, -40, 0)
      ..close();
    final lengua = Path()
      ..moveTo(55, 75)
      ..relativeQuadraticBezierTo(5, 14, 10, 0)
      ..close();
    final boca = Path()
      ..moveTo(51, 72)
      ..relativeQuadraticBezierTo(9, 7, 18, 0);

    canvas
      ..drawPath(cuerpo, _relleno(VetcatIlustracion.perroCuerpo))
      ..drawPath(pecho, _relleno(VetcatIlustracion.perroClaro))
      ..drawOval(
        _ovalo(60, 54, 33, 34),
        _relleno(VetcatIlustracion.perroCabeza),
      )
      ..drawPath(orejas, _relleno(VetcatIlustracion.perroOreja))
      ..drawOval(_ovalo(60, 68, 20, 17), _relleno(VetcatIlustracion.perroClaro))
      ..drawCircle(const Offset(47, 49), 4.6, _relleno(tinta))
      ..drawCircle(const Offset(73, 49), 4.6, _relleno(tinta))
      ..drawCircle(
        const Offset(48.6, 47.4),
        1.5,
        _relleno(VetcatIlustracion.brillo),
      )
      ..drawCircle(
        const Offset(74.6, 47.4),
        1.5,
        _relleno(VetcatIlustracion.brillo),
      )
      ..drawOval(_ovalo(60, 61, 7.5, 5.5), _relleno(tinta))
      ..drawPath(lengua, _relleno(VetcatIlustracion.perroLengua))
      ..drawPath(boca, _trazo(tinta, 2.2))
      ..drawPath(collar, _relleno(VetcatColores.principal))
      ..drawCircle(const Offset(60, 98), 5, _relleno(VetcatColores.acento));
  }

  @override
  bool shouldRepaint(_Perro anterior) => false;
}

class _Gato extends CustomPainter {
  const _Gato();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120);

    final cuerpo = Path()
      ..moveTo(30, 120)
      ..relativeCubicTo(0, -27, 12, -42, 30, -42)
      ..relativeCubicTo(18, 0, 30, 15, 30, 42)
      ..close();
    final pecho = Path()
      ..moveTo(47, 120)
      ..relativeCubicTo(0, -18, 5, -30, 13, -30)
      ..relativeCubicTo(8, 0, 13, 12, 13, 30)
      ..close();
    final orejas = Path()
      ..addPolygon(const [Offset(28, 44), Offset(27, 10), Offset(52, 29)], true)
      ..addPolygon(const [
        Offset(92, 44),
        Offset(93, 10),
        Offset(68, 29),
      ], true);
    final interior = Path()
      ..addPolygon(const [Offset(32, 35), Offset(31, 18), Offset(44, 28)], true)
      ..addPolygon(const [
        Offset(88, 35),
        Offset(89, 18),
        Offset(76, 28),
      ], true);
    final nariz = Path()
      ..addPolygon(const [
        Offset(55.5, 63),
        Offset(64.5, 63),
        Offset(60, 68),
      ], true);
    final boca = Path()
      ..moveTo(60, 68)
      ..relativeQuadraticBezierTo(-1, 5, -7, 4)
      ..moveTo(60, 68)
      ..relativeQuadraticBezierTo(1, 5, 7, 4);

    canvas
      ..drawPath(cuerpo, _relleno(VetcatIlustracion.gatoCuerpo))
      ..drawPath(pecho, _relleno(VetcatIlustracion.gatoClaro))
      ..drawPath(orejas, _relleno(VetcatIlustracion.gatoOreja))
      ..drawPath(interior, _relleno(VetcatIlustracion.gatoRosa))
      ..drawOval(
        _ovalo(60, 55, 34, 30),
        _relleno(VetcatIlustracion.gatoCabeza),
      );

    final raya = _trazo(VetcatIlustracion.gatoRaya, 3);
    for (final (x1, y1, x2, y2) in const [
      (60.0, 26.0, 60.0, 39.0),
      (49.0, 28.0, 52.0, 39.0),
      (71.0, 28.0, 68.0, 39.0),
      (27.0, 54.0, 38.0, 56.0),
      (28.0, 64.0, 39.0, 63.0),
      (93.0, 54.0, 82.0, 56.0),
      (92.0, 64.0, 81.0, 63.0),
    ]) {
      canvas.drawLine(Offset(x1, y1), Offset(x2, y2), raya);
    }

    canvas.drawOval(
      _ovalo(60, 69, 17, 12),
      _relleno(VetcatIlustracion.gatoClaro),
    );
    for (final x in const [46.0, 74.0]) {
      canvas
        ..drawOval(_ovalo(x, 53, 6, 7), _relleno(VetcatIlustracion.gatoOjo))
        ..drawOval(_ovalo(x, 53, 2.2, 6), _relleno(VetcatIlustracion.tinta))
        ..drawCircle(
          Offset(x + 2, 50),
          1.6,
          _relleno(VetcatIlustracion.brillo),
        );
    }
    canvas
      ..drawPath(nariz, _relleno(VetcatIlustracion.gatoNariz))
      ..drawPath(boca, _trazo(VetcatIlustracion.gatoBoca, 1.6));

    final bigote = _trazo(VetcatIlustracion.brillo, 1.3);
    for (final (x1, y1, x2, y2) in const [
      (43.0, 68.0, 18.0, 65.0),
      (43.0, 72.0, 20.0, 77.0),
      (77.0, 68.0, 102.0, 65.0),
      (77.0, 72.0, 100.0, 77.0),
    ]) {
      canvas.drawLine(Offset(x1, y1), Offset(x2, y2), bigote);
    }
  }

  @override
  bool shouldRepaint(_Gato anterior) => false;
}
