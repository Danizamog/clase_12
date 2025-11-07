import 'package:clase_12/modelos/modelo_nodo.dart';
import 'package:flutter/material.dart';
import 'dart:math';

class DibujoNodo extends CustomPainter {
  final List<ModeloNodo> vNodo;
  final List<Conexion> conexiones;
  final bool mostrarDistancias;
  final List<int>? rutaOptima;
  final int? indiceAnimacion;
  final int? nodoSeleccionado;
  final Conexion? conexionTemporal;
  final bool animacionActiva;

  DibujoNodo({
    required this.vNodo,
    required this.conexiones,
    this.mostrarDistancias = false,
    this.rutaOptima,
    this.indiceAnimacion,
    this.nodoSeleccionado,
    this.conexionTemporal,
    this.animacionActiva = false,
    super.repaint,
  });

  @override
  void paint(Canvas canvas, Size size) {
    _dibujarConexiones(canvas);
    _dibujarConexionTemporal(canvas);
    _dibujarNodos(canvas);
  }

  void _dibujarConexiones(Canvas canvas) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    for (int i = 0; i < conexiones.length; i++) {
      final conexion = conexiones[i];
      if (conexion.desde >= vNodo.length || conexion.hasta >= vNodo.length) {
        continue;
      }

      final nodoDesde = vNodo[conexion.desde];
      final nodoHasta = vNodo[conexion.hasta];

      // Configurar estilo basado en el estado
      if (conexion.resaltada) {
        paint.color = Colors.amber;
        paint.strokeWidth = 4;
      } else if (animacionActiva &&
          rutaOptima != null &&
          indiceAnimacion != null) {
        // Animación de ruta óptima MEJORADA
        bool enRutaAnimada = _estaEnRutaAnimada(conexion);
        if (enRutaAnimada) {
          // Efecto de progreso en la animación
          double progreso = _calcularProgresoAnimacion(conexion);
          paint.color = _interpolarColor(Colors.blue, Colors.green, progreso);
          paint.strokeWidth = 4 + (2 * progreso);
          paint.maskFilter = MaskFilter.blur(BlurStyle.normal, 3 * progreso);
        } else {
          paint.color = Colors.grey.shade400;
          paint.strokeWidth = 2;
          paint.maskFilter = null;
        }
      } else if (conexion.esOptima) {
        paint.color = Colors.green;
        paint.strokeWidth = 3.5;
      } else {
        paint.color = conexion.color;
        paint.strokeWidth = 2.5;
      }

      // Dibujar línea principal
      canvas.drawLine(
        Offset(nodoDesde.x, nodoDesde.y),
        Offset(nodoHasta.x, nodoHasta.y),
        paint,
      );

      // Dibujar distancia
      if (mostrarDistancias && !conexion.temporal) {
        _dibujarTextoDistancia(canvas, conexion, nodoDesde, nodoHasta);
      }

      // Dibujar efecto de "viaje" durante animación
      bool enRutaAnimada = _estaEnRutaAnimada(conexion);
      if (animacionActiva &&
          enRutaAnimada &&
          indiceAnimacion! < rutaOptima!.length) {
        _dibujarEfectoViaje(canvas, conexion, nodoDesde, nodoHasta);
      }
    }
  }

  bool _estaEnRutaAnimada(Conexion conexion) {
    if (rutaOptima == null || indiceAnimacion == null) return false;

    for (int j = 0; j < min(indiceAnimacion! + 1, rutaOptima!.length); j++) {
      int actual = rutaOptima![j];
      int siguiente = rutaOptima![(j + 1) % rutaOptima!.length];

      if ((conexion.desde == actual && conexion.hasta == siguiente) ||
          (conexion.desde == siguiente && conexion.hasta == actual)) {
        return true;
      }
    }
    return false;
  }

  double _calcularProgresoAnimacion(Conexion conexion) {
    if (rutaOptima == null || indiceAnimacion == null) return 0.0;

    for (int j = 0; j < min(indiceAnimacion! + 1, rutaOptima!.length); j++) {
      int actual = rutaOptima![j];
      int siguiente = rutaOptima![(j + 1) % rutaOptima!.length];

      if ((conexion.desde == actual && conexion.hasta == siguiente) ||
          (conexion.desde == siguiente && conexion.hasta == actual)) {
        // Última conexión animada tiene progreso completo
        return j < indiceAnimacion! ? 1.0 : 0.7;
      }
    }
    return 0.0;
  }

  Color _interpolarColor(Color inicio, Color fin, double progreso) {
    return Color.lerp(inicio, fin, progreso)!;
  }

  void _dibujarEfectoViaje(
    Canvas canvas,
    Conexion conexion,
    ModeloNodo desde,
    ModeloNodo hasta,
  ) {
    final paint = Paint()
      ..color = Colors.yellow.withOpacity(0.8)
      ..style = PaintingStyle.fill;

    // Calcular posición del "viajero" en la conexión
    double progreso = _calcularProgresoAnimacion(conexion);
    if (progreso < 0.3) return; // Solo mostrar cuando está avanzado

    final posX = desde.x + (hasta.x - desde.x) * progreso;
    final posY = desde.y + (hasta.y - desde.y) * progreso;

    // Dibujar círculo viajero
    canvas.drawCircle(Offset(posX, posY), 8, paint);

    // Efecto de brillo
    final brilloPaint = Paint()
      ..color = Colors.white.withOpacity(0.6)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(posX, posY), 4, brilloPaint);
  }

  void _dibujarTextoDistancia(
    Canvas canvas,
    Conexion conexion,
    ModeloNodo desde,
    ModeloNodo hasta,
  ) {
    final puntoMedio = Offset((desde.x + hasta.x) / 2, (desde.y + hasta.y) / 2);

    final textStyle = TextStyle(
      color: Colors.black87,
      fontSize: 11,
      fontWeight: FontWeight.w600,
      backgroundColor: Colors.white.withOpacity(0.9),
    );

    final textPainter = TextPainter(
      text: TextSpan(
        text: '${conexion.distancia.toStringAsFixed(1)}u',
        style: textStyle,
      ),
      textDirection: TextDirection.ltr,
    );

    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(
        puntoMedio.dx - textPainter.width / 2,
        puntoMedio.dy - textPainter.height / 2 - 15,
      ),
    );
  }

  void _dibujarConexionTemporal(Canvas canvas) {
    if (conexionTemporal != null &&
        conexionTemporal!.desde < vNodo.length &&
        nodoSeleccionado != null &&
        nodoSeleccionado! < vNodo.length) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.orange.withOpacity(0.7)
        ..strokeCap = StrokeCap.round;

      final nodoDesde = vNodo[conexionTemporal!.desde];
      final nodoHasta = vNodo[nodoSeleccionado!];

      // Línea punteada para conexión temporal
      final dashWidth = 8.0;
      final dashSpace = 4.0;
      final distance =
          (Offset(nodoHasta.x, nodoHasta.y) - Offset(nodoDesde.x, nodoDesde.y))
              .distance;
      final repetitions = (distance / (dashWidth + dashSpace)).floor();

      for (int i = 0; i < repetitions; i++) {
        final startT = (i * (dashWidth + dashSpace)) / distance;
        final endT = ((i * (dashWidth + dashSpace)) + dashWidth) / distance;

        final start = Offset.lerp(
          Offset(nodoDesde.x, nodoDesde.y),
          Offset(nodoHasta.x, nodoHasta.y),
          startT,
        )!;

        final end = Offset.lerp(
          Offset(nodoDesde.x, nodoDesde.y),
          Offset(nodoHasta.x, nodoHasta.y),
          endT,
        )!;

        canvas.drawLine(start, end, paint);
      }
    }
  }

  void _dibujarNodos(Canvas canvas) {
    for (int i = 0; i < vNodo.length; i++) {
      final nodo = vNodo[i];
      _dibujarNodoIndividual(canvas, nodo, i);
    }
  }

  void _dibujarNodoIndividual(Canvas canvas, ModeloNodo nodo, int index) {
    final paint = Paint()..style = PaintingStyle.fill;
    final bordePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    // Sombra suave
    final sombraPaint = Paint()
      ..color = Colors.black.withOpacity(0.2)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

    canvas.drawCircle(Offset(nodo.x + 1, nodo.y + 1), nodo.radio, sombraPaint);

    // Gradiente del nodo
    final rect = Rect.fromCircle(
      center: Offset(nodo.x, nodo.y),
      radius: nodo.radio,
    );

    Color colorBase = nodo.resaltado ? Colors.amber.shade400 : nodo.color;

    final gradient = RadialGradient(
      center: const Alignment(-0.3, -0.3),
      radius: 0.8,
      colors: [colorBase, Color.lerp(colorBase, Colors.black, 0.3)!],
      stops: const [0.6, 1.0],
    );

    paint.shader = gradient.createShader(rect);
    canvas.drawCircle(Offset(nodo.x, nodo.y), nodo.radio, paint);

    // Efectos de estado
    if (nodo.seleccionado) {
      bordePaint.color = Colors.yellow;
      bordePaint.strokeWidth = 4;

      final pulsoPaint = Paint()
        ..color = Colors.yellow.withOpacity(0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;

      canvas.drawCircle(Offset(nodo.x, nodo.y), nodo.radio + 8, pulsoPaint);
    } else if (nodo.siendoArrastrado) {
      bordePaint.color = Colors.blue.shade600;
      bordePaint.strokeWidth = 4;
    } else if (nodo.resaltado) {
      bordePaint.color = Colors.amber;
      bordePaint.strokeWidth = 3;
    } else {
      bordePaint.color = Colors.black87;
      bordePaint.strokeWidth = 2.5;
    }

    canvas.drawCircle(Offset(nodo.x, nodo.y), nodo.radio, bordePaint);

    // Indicador especial para nodo seleccionado para conexión
    if (index == nodoSeleccionado) {
      final anilloSeleccion = Paint()
        ..color = Colors.orange.withOpacity(0.4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;

      canvas.drawCircle(
        Offset(nodo.x, nodo.y),
        nodo.radio + 12,
        anilloSeleccion,
      );
    }

    // Efecto especial durante animación
    if (animacionActiva && rutaOptima != null && indiceAnimacion != null) {
      if (rutaOptima!.contains(index) &&
          indiceAnimacion! >= rutaOptima!.indexOf(index)) {
        final efectoAnimacion = Paint()
          ..color = Colors.green.withOpacity(0.3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4;

        canvas.drawCircle(
          Offset(nodo.x, nodo.y),
          nodo.radio + 6,
          efectoAnimacion,
        );
      }
    }

    // Texto del nodo
    _dibujarTextoNodo(canvas, nodo, index);
  }

  void _dibujarTextoNodo(Canvas canvas, ModeloNodo nodo, int index) {
    final textStyle = TextStyle(
      color: Colors.white,
      fontSize: nodo.radio * 0.5,
      fontWeight: FontWeight.bold,
      shadows: [
        Shadow(
          color: Colors.black.withOpacity(0.8),
          blurRadius: 3,
          offset: const Offset(1, 1),
        ),
      ],
    );

    final textPainter = TextPainter(
      text: TextSpan(
        text: nodo.nombre.isNotEmpty ? nodo.nombre : '${index + 1}',
        style: textStyle,
      ),
      textDirection: TextDirection.ltr,
    );

    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(nodo.x - textPainter.width / 2, nodo.y - textPainter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return true;
  }
}
