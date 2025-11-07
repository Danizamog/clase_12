import 'package:flutter/material.dart';

enum TipoMensaje { exito, error, info, advertencia }

class ModeloNodo {
  double x, y, radio;
  Color color;
  String nombre;
  String mensaje;
  bool seleccionado;
  bool siendoArrastrado;
  bool resaltado;

  ModeloNodo({
    required this.x,
    required this.y,
    required this.radio,
    required this.color,
    required this.nombre,
    required this.mensaje,
    this.seleccionado = false,
    this.siendoArrastrado = false,
    this.resaltado = false,
  });

  ModeloNodo copyWith({
    double? x,
    double? y,
    double? radio,
    Color? color,
    String? nombre,
    String? mensaje,
    bool? seleccionado,
    bool? siendoArrastrado,
    bool? resaltado,
  }) {
    return ModeloNodo(
      x: x ?? this.x,
      y: y ?? this.y,
      radio: radio ?? this.radio,
      color: color ?? this.color,
      nombre: nombre ?? this.nombre,
      mensaje: mensaje ?? this.mensaje,
      seleccionado: seleccionado ?? this.seleccionado,
      siendoArrastrado: siendoArrastrado ?? this.siendoArrastrado,
      resaltado: resaltado ?? this.resaltado,
    );
  }
}

class Conexion {
  int desde;
  int hasta;
  double distancia;
  Color color;
  bool esOptima;
  bool temporal;
  bool resaltada;

  Conexion({
    required this.desde,
    required this.hasta,
    required this.distancia,
    this.color = Colors.grey,
    this.esOptima = false,
    this.temporal = false,
    this.resaltada = false,
  });

  Conexion copyWith({
    int? desde,
    int? hasta,
    double? distancia,
    Color? color,
    bool? esOptima,
    bool? temporal,
    bool? resaltada,
  }) {
    return Conexion(
      desde: desde ?? this.desde,
      hasta: hasta ?? this.hasta,
      distancia: distancia ?? this.distancia,
      color: color ?? this.color,
      esOptima: esOptima ?? this.esOptima,
      temporal: temporal ?? this.temporal,
      resaltada: resaltada ?? this.resaltada,
    );
  }
}

class RutaSolucion {
  List<int> ruta;
  double distanciaTotal;
  int generacion;
  Duration tiempoEjecucion;

  RutaSolucion({
    required this.ruta,
    required this.distanciaTotal,
    required this.generacion,
    required this.tiempoEjecucion,
  });
}

class EstadisticasTSP {
  final int totalNodos;
  final int totalConexiones;
  final double distanciaPromedio;
  final RutaSolucion? mejorSolucion;
  final bool esConexo;

  EstadisticasTSP({
    required this.totalNodos,
    required this.totalConexiones,
    required this.distanciaPromedio,
    this.mejorSolucion,
    required this.esConexo,
  });
}
