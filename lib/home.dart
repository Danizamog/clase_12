import 'package:clase_12/dibujos/dibuja_nodo.dart';
import 'package:clase_12/modelos/modelo_nodo.dart';
import 'package:flutter/material.dart';
import 'dart:math';
import 'dart:async';

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with TickerProviderStateMixin {
  // Estados principales
  int _modo = -1;
  final List<ModeloNodo> _vNodo = [];
  final List<Conexion> _conexiones = [];
  bool _mostrarDistancias = true;
  bool _ejecutandoAnimacion = false;
  List<int>? _rutaOptima;
  int _indiceAnimacion = -1;
  RutaSolucion? _mejorSolucion;
  EstadisticasTSP? _estadisticas;

  // Estados de interacción
  int? _nodoSeleccionado;
  int? _nodoArrastrado;
  Conexion? _conexionTemporal;
  Timer? _dobleClickTimer;
  int? _primerClickNodo;
  bool _animacionActiva = false;

  // Control de rendimiento
  final _repintadoStream = StreamController<bool>.broadcast();
  Timer? _animacionTimer;
  Timer? _estadisticasTimer;

  // Cache para distancias entre nodos
  final Map<String, double> _cacheDistancias = {};

  // Debug
  bool _debugMode = false;
  // Control para evitar que los SnackBars se acumulen o se repitan
  String? _ultimoMensaje;
  TipoMensaje? _ultimoTipoMensaje;
  DateTime? _ultimaHoraMensaje;
  final Duration _cooldownInfo = const Duration(milliseconds: 800);
  final Duration _dedupeDuration = const Duration(seconds: 2);

  // Colores y temas
  final List<Color> _coloresDisponibles = [
    Colors.blue.shade600,
    Colors.red.shade600,
    Colors.green.shade600,
    Colors.orange.shade600,
    Colors.purple.shade600,
    Colors.teal.shade600,
    Colors.pink.shade600,
    Colors.indigo.shade600,
    Colors.cyan.shade600,
    Colors.deepOrange.shade600,
  ];

  // Configuración algoritmo genético mejorado
  final int _poblacionSize = 100;
  final int _maxGeneraciones = 2000;
  final double _tasaMutacion = 0.08;
  final double _tasaElitismo = 0.1;

  @override
  void initState() {
    super.initState();
    _iniciarActualizacionEstadisticas();
  }

  @override
  void dispose() {
    _animacionTimer?.cancel();
    _dobleClickTimer?.cancel();
    _estadisticasTimer?.cancel();
    _repintadoStream.close();
    super.dispose();
  }

  void _iniciarActualizacionEstadisticas() {
    _estadisticasTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      _actualizarEstadisticas();
    });
  }

  void _actualizarEstadisticas() {
    final stats = EstadisticasTSP(
      totalNodos: _vNodo.length,
      totalConexiones: _conexiones.length,
      distanciaPromedio: _calcularDistanciaPromedio(),
      mejorSolucion: _mejorSolucion,
      esConexo: _esGrafoConexo(),
    );

    if (mounted) {
      setState(() {
        _estadisticas = stats;
      });
    }
  }

  double _calcularDistanciaPromedio() {
    if (_conexiones.isEmpty) return 0;
    final total = _conexiones.map((c) => c.distancia).reduce((a, b) => a + b);
    return total / _conexiones.length;
  }

  // ========== SISTEMA DE VALIDACIÓN MEJORADO ==========

  bool _esGrafoConexo() {
    if (_vNodo.isEmpty || _conexiones.isEmpty) return false;

    Set<int> visitados = {};
    List<int> porVisitar = [0];

    while (porVisitar.isNotEmpty) {
      int actual = porVisitar.removeLast();
      visitados.add(actual);

      // Encontrar todos los nodos conectados al actual
      for (var conexion in _conexiones) {
        if (conexion.desde == actual && !visitados.contains(conexion.hasta)) {
          porVisitar.add(conexion.hasta);
        } else if (conexion.hasta == actual &&
            !visitados.contains(conexion.desde)) {
          porVisitar.add(conexion.desde);
        }
      }
    }

    return visitados.length == _vNodo.length;
  }

  bool _esRutaValida(List<int> ruta) {
    // Verificar que contiene todos los nodos exactamente una vez
    if (ruta.toSet().length != _vNodo.length) {
      if (_debugMode) print('❌ Ruta inválida: no contiene todos los nodos');
      return false;
    }

    // Verificar que todas las conexiones consecutivas existan
    for (int i = 0; i < ruta.length; i++) {
      int actual = ruta[i];
      int siguiente = ruta[(i + 1) % ruta.length];

      bool conexionExiste = _conexiones.any(
        (conexion) =>
            (conexion.desde == actual && conexion.hasta == siguiente) ||
            (conexion.desde == siguiente && conexion.hasta == actual),
      );

      if (!conexionExiste) {
        if (_debugMode)
          print('❌ Conexión inexistente: ${actual + 1} → ${siguiente + 1}');
        return false;
      }
    }

    return true;
  }

  double _calcularDistanciaReal(int a, int b) {
    // Usar cache para optimizar
    final key = a < b ? '$a-$b' : '$b-$a';
    if (_cacheDistancias.containsKey(key)) {
      return _cacheDistancias[key]!;
    }

    // Buscar en conexiones existentes
    for (var conexion in _conexiones) {
      if ((conexion.desde == a && conexion.hasta == b) ||
          (conexion.desde == b && conexion.hasta == a)) {
        _cacheDistancias[key] = conexion.distancia;
        return conexion.distancia;
      }
    }

    // Si no hay conexión, calcular distancia euclidiana
    final distancia = _calcularDistancia(a, b);
    _cacheDistancias[key] = distancia;
    return distancia;
  }

  double _calcularDistanciaRuta(List<int> ruta) {
    if (!_esRutaValida(ruta)) {
      return double.maxFinite;
    }

    double distancia = 0;
    for (int i = 0; i < ruta.length; i++) {
      int actual = ruta[i];
      int siguiente = ruta[(i + 1) % ruta.length];
      distancia += _calcularDistanciaReal(actual, siguiente);
    }
    return distancia;
  }

  void _debuggearSolucion() {
    if (_rutaOptima == null || _mejorSolucion == null) return;

    print('\n=== DEBUG SOLUCIÓN ===');
    print('Ruta: ${_rutaOptima!.map((n) => n + 1).toList()}');
    print('Distancia reportada: ${_mejorSolucion!.distanciaTotal}u');

    // Calcular manualmente
    double totalManual = 0;
    for (int i = 0; i < _rutaOptima!.length; i++) {
      int desde = _rutaOptima![i];
      int hasta = _rutaOptima![(i + 1) % _rutaOptima!.length];
      double dist = _calcularDistanciaReal(desde, hasta);
      totalManual += dist;
      print('${desde + 1} → ${hasta + 1}: ${dist.toStringAsFixed(1)}u');
    }

    print('Total manual: ${totalManual.toStringAsFixed(2)}u');

    double diferencia = (totalManual - _mejorSolucion!.distanciaTotal).abs();
    if (diferencia > 0.1) {
      print(
        '❌ INCONSISTENCIA: Diferencia de ${diferencia.toStringAsFixed(2)}u',
      );
    } else {
      print('✅ Consistencia verificada');
    }

    // Verificar validez de la ruta
    if (_esRutaValida(_rutaOptima!)) {
      print('✅ Ruta válida');
    } else {
      print('❌ Ruta inválida');
    }
    print('=====================\n');
  }

  // ========== ALGORITMO GENÉTICO MEJORADO ==========

  void _resolverTSP() async {
    if (_vNodo.length < 3) {
      _mostrarMensaje(
        'Se necesitan al menos 3 nodos para resolver el TSP',
        tipo: TipoMensaje.error,
      );
      return;
    }

    // VERIFICACIÓN PREVIA
    if (!_esGrafoConexo()) {
      _mostrarMensaje(
        'El grafo no está completamente conectado.\n'
        'Usa "Auto Conex" o conecta todos los nodos manualmente.',
        tipo: TipoMensaje.error,
        duracion: const Duration(seconds: 5),
      );
      return;
    }

    setState(() {
      _ejecutandoAnimacion = true;
    });

    final inicio = DateTime.now();
    final solucion = await Future(() => _ejecutarAlgoritmoGeneticoMejorado());
    final tiempoEjecucion = DateTime.now().difference(inicio);

    // VERIFICAR SOLUCIÓN ENCONTRADA
    if (solucion.distanciaTotal >= double.maxFinite * 0.9) {
      _mostrarMensaje(
        'No se encontró una ruta válida.\n'
        'Verifica que todas las conexiones necesarias existan.',
        tipo: TipoMensaje.error,
        duracion: const Duration(seconds: 5),
      );
      setState(() {
        _ejecutandoAnimacion = false;
      });
      return;
    }

    final solucionCompleta = RutaSolucion(
      ruta: solucion.ruta,
      distanciaTotal: solucion.distanciaTotal,
      generacion: solucion.generacion,
      tiempoEjecucion: tiempoEjecucion,
    );

    setState(() {
      _mejorSolucion = solucionCompleta;
      _rutaOptima = solucion.ruta;
      _ejecutandoAnimacion = false;
    });

    // DEBUGGEAR SOLUCIÓN
    _debuggearSolucion();

    _mostrarMensaje(
      'Solución encontrada\n'
      'Distancia: ${solucion.distanciaTotal.toStringAsFixed(2)}u\n'
      'Generación: ${solucion.generacion}\n'
      'Tiempo: ${tiempoEjecucion.inMilliseconds}ms',
      tipo: TipoMensaje.exito,
      duracion: const Duration(seconds: 4),
    );
    _solicitarRepintado();
  }

  RutaSolucion _ejecutarAlgoritmoGeneticoMejorado() {
    if (_debugMode) {
      print('=== INICIANDO ALGORITMO GENÉTICO ===');
      print('Nodos: ${_vNodo.length}, Conexiones: ${_conexiones.length}');
      print('Grafo conexo: ${_esGrafoConexo()}');
    }

    List<List<int>> poblacion = _inicializarPoblacion();
    List<int> mejorRuta = List.from(poblacion[0]);
    double mejorDistancia = _calcularDistanciaRuta(mejorRuta);
    int generacion = 0;
    int generacionesSinMejora = 0;
    final int elitismoCount = (_poblacionSize * _tasaElitismo).floor();

    for (generacion = 0; generacion < _maxGeneraciones; generacion++) {
      final List<double> fitness = poblacion
          .map(_calcularDistanciaRuta)
          .toList();

      // Encontrar el mejor de esta generación
      double mejorDistanciaGeneracion = mejorDistancia;
      for (int i = 0; i < poblacion.length; i++) {
        if (fitness[i] < mejorDistancia) {
          mejorDistancia = fitness[i];
          mejorRuta = List.from(poblacion[i]);
          mejorDistanciaGeneracion = mejorDistancia;
          generacionesSinMejora = 0;
        }
      }

      // Si no hay mejora, incrementar contador
      if (mejorDistanciaGeneracion >= mejorDistancia) {
        generacionesSinMejora++;
      }

      // Crear nueva población con elitismo
      List<List<int>> nuevaPoblacion = [];

      // Seleccionar los mejores individuos (elitismo)
      final indicesOrdenados = List.generate(fitness.length, (i) => i)
        ..sort((a, b) => fitness[a].compareTo(fitness[b]));

      for (int i = 0; i < elitismoCount && i < indicesOrdenados.length; i++) {
        nuevaPoblacion.add(List.from(poblacion[indicesOrdenados[i]]));
      }

      // Completar la población con cruce y mutación
      while (nuevaPoblacion.length < _poblacionSize) {
        final padre1 = _seleccionarPadrePorTorneo(poblacion, fitness);
        final padre2 = _seleccionarPadrePorTorneo(poblacion, fitness);

        List<int> hijo;
        if (Random().nextDouble() < 0.8) {
          hijo = _cruzarOX(padre1, padre2);
        } else {
          hijo = List.from(padre1);
        }

        final hijoMutado = _mutarInversion(hijo);
        nuevaPoblacion.add(hijoMutado);
      }

      poblacion = nuevaPoblacion;

      // Criterio de parada temprana
      if (generacionesSinMejora > 200) {
        if (_debugMode) print('Parada temprana en generación $generacion');
        break;
      }

      // Log cada 100 generaciones
      if (_debugMode && generacion % 100 == 0) {
        print('Gen $generacion: Mejor = ${mejorDistancia.toStringAsFixed(2)}');
      }
    }

    if (_debugMode) {
      print('=== ALGORITMO FINALIZADO ===');
      print('Mejor distancia: ${mejorDistancia.toStringAsFixed(2)}');
      print('Generaciones: $generacion');
      print('Ruta válida: ${_esRutaValida(mejorRuta)}');
    }

    return RutaSolucion(
      ruta: mejorRuta,
      distanciaTotal: mejorDistancia,
      generacion: generacion,
      tiempoEjecucion: Duration.zero,
    );
  }

  List<List<int>> _inicializarPoblacion() {
    List<List<int>> poblacion = [];
    final List<int> base = List.generate(_vNodo.length, (i) => i);

    for (int i = 0; i < _poblacionSize; i++) {
      final ruta = List<int>.from(base)..shuffle();
      poblacion.add(ruta);
    }

    return poblacion;
  }

  List<int> _seleccionarPadrePorTorneo(
    List<List<int>> poblacion,
    List<double> fitness,
  ) {
    final torneoSize = 3;
    int mejorIndice = Random().nextInt(poblacion.length);
    double mejorFitness = fitness[mejorIndice];

    for (int i = 1; i < torneoSize; i++) {
      final candidatoIndice = Random().nextInt(poblacion.length);
      if (fitness[candidatoIndice] < mejorFitness) {
        mejorIndice = candidatoIndice;
        mejorFitness = fitness[candidatoIndice];
      }
    }

    return poblacion[mejorIndice];
  }

  List<int> _cruzarOX(List<int> padre1, List<int> padre2) {
    final length = padre1.length;
    final start = Random().nextInt(length);
    final end = Random().nextInt(length - start) + start;

    final List<int> hijo = List<int>.filled(length, -1);

    // Copiar segmento del padre1
    for (int i = start; i <= end; i++) {
      hijo[i] = padre1[i];
    }

    // Completar con elementos del padre2 en orden
    int currentPos = (end + 1) % length;
    for (int i = 0; i < length; i++) {
      final elemento = padre2[(end + 1 + i) % length];
      if (!hijo.contains(elemento)) {
        hijo[currentPos] = elemento;
        currentPos = (currentPos + 1) % length;
      }
    }

    return hijo;
  }

  List<int> _mutarInversion(List<int> ruta) {
    final List<int> nuevaRuta = List<int>.from(ruta);
    if (Random().nextDouble() < _tasaMutacion) {
      final start = Random().nextInt(nuevaRuta.length);
      final end = Random().nextInt(nuevaRuta.length - start) + start;

      // Invertir el segmento
      for (int i = start, j = end; i < j; i++, j--) {
        final temp = nuevaRuta[i];
        nuevaRuta[i] = nuevaRuta[j];
        nuevaRuta[j] = temp;
      }
    }
    return nuevaRuta;
  }

  // ========== ANIMACIÓN MEJORADA ==========

  void _iniciarAnimacion() {
    if (_rutaOptima == null) {
      _mostrarMensaje(
        'Primero resuelve el TSP para ver la animación',
        tipo: TipoMensaje.error,
      );
      return;
    }

    // Verificar que la ruta sea válida antes de animar
    if (!_esRutaValida(_rutaOptima!)) {
      _mostrarMensaje(
        'La ruta óptima no es válida para animar',
        tipo: TipoMensaje.error,
      );
      return;
    }

    setState(() {
      _indiceAnimacion = 0;
      _animacionActiva = true;
    });

    // Resetear colores de conexiones
    for (var conexion in _conexiones) {
      conexion.esOptima = false;
      conexion.color = Colors.grey.shade600;
    }

    _animacionTimer?.cancel();
    _animacionTimer = Timer.periodic(const Duration(milliseconds: 500), (
      timer,
    ) {
      setState(() {
        _indiceAnimacion = (_indiceAnimacion ?? 0) + 1;
        if (_indiceAnimacion! >= _rutaOptima!.length) {
          timer.cancel();
          _animacionActiva = false;
          _marcarConexionesOptimas();
          _mostrarMensaje('Animación completada', tipo: TipoMensaje.exito);
        }
      });
      _solicitarRepintado();
    });

    _mostrarMensaje(
      'Iniciando animación de la ruta óptima...',
      tipo: TipoMensaje.info,
    );
  }

  void _marcarConexionesOptimas() {
    for (var conexion in _conexiones) {
      conexion.esOptima = false;
      conexion.color = Colors.grey.shade600;
    }

    if (_rutaOptima != null) {
      for (int i = 0; i < _rutaOptima!.length; i++) {
        final desde = _rutaOptima![i];
        final hasta = _rutaOptima![(i + 1) % _rutaOptima!.length];
        _marcarConexionComoOptima(desde, hasta);
      }
    }
  }

  void _marcarConexionComoOptima(int desde, int hasta) {
    for (var conexion in _conexiones) {
      if ((conexion.desde == desde && conexion.hasta == hasta) ||
          (conexion.desde == hasta && conexion.hasta == desde)) {
        conexion.esOptima = true;
        conexion.color = Colors.green;
        break;
      }
    }
  }

  // ========== INTERFAZ DE USUARIO (sin cambios mayores) ==========

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: _buildAppBar(),
      body: _buildBody(),
      bottomNavigationBar: _buildBottomAppBar(),
      floatingActionButton: _buildFloatingActions(),
    );
  }

  AppBar _buildAppBar() {
    return AppBar(
      title: const Text(
        'Algoritmo del Viajante - Genético',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
      ),
      backgroundColor: Colors.blue.shade800,
      foregroundColor: Colors.white,
      elevation: 8,
      shadowColor: Colors.black.withOpacity(0.3),
      actions: _buildAppBarActions(),
    );
  }

  List<Widget> _buildAppBarActions() {
    return [
      if (_estadisticas != null) ...[
        Tooltip(
          message:
              'Estadísticas del grafo${_estadisticas!.esConexo ? '' : ' (NO CONEXO)'}',
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _estadisticas!.esConexo
                  ? Colors.white.withOpacity(0.15)
                  : Colors.orange.withOpacity(0.8),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Icon(
                  _estadisticas!.esConexo ? Icons.analytics : Icons.warning,
                  size: 16,
                  color: _estadisticas!.esConexo ? Colors.white : Colors.yellow,
                ),
                const SizedBox(width: 6),
                Text(
                  '${_estadisticas!.totalNodos}N ${_estadisticas!.totalConexiones}C',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color: _estadisticas!.esConexo
                        ? Colors.white
                        : Colors.yellow,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
      ],
      if (_mejorSolucion != null) ...[
        Tooltip(
          message: 'Mejor solución encontrada',
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.green.shade600,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const Icon(Icons.emoji_events, size: 16, color: Colors.yellow),
                const SizedBox(width: 6),
                Text(
                  '${_mejorSolucion!.distanciaTotal.toStringAsFixed(1)}u',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
      ],
      // Botón de debug
      IconButton(
        icon: Icon(_debugMode ? Icons.bug_report : Icons.bug_report_outlined),
        onPressed: () {
          setState(() {
            _debugMode = !_debugMode;
          });
          _mostrarMensaje(
            _debugMode ? 'Modo debug activado' : 'Modo debug desactivado',
            tipo: TipoMensaje.info,
          );
        },
        tooltip: 'Modo Debug',
      ),
    ];
  }

  // ... (el resto de los métodos de UI se mantienen igual que antes)

  Widget _buildBody() {
    return Stack(
      children: [
        _buildFondo(),

        StreamBuilder<bool>(
          stream: _repintadoStream.stream,
          initialData: true,
          builder: (context, snapshot) {
            return CustomPaint(
              painter: DibujoNodo(
                vNodo: _vNodo,
                conexiones: _conexiones,
                mostrarDistancias: _mostrarDistancias,
                rutaOptima: _rutaOptima,
                indiceAnimacion: _indiceAnimacion,
                nodoSeleccionado: _nodoSeleccionado,
                conexionTemporal: _conexionTemporal,
                animacionActiva: _animacionActiva,
              ),
              size: Size.infinite,
            );
          },
        ),

        _buildSistemaInteraccion(),

        ..._buildOverlays(),

        if (_ejecutandoAnimacion) _buildOverlayCarga(),
      ],
    );
  }

  Widget _buildFondo() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.blue.shade50,
            Colors.grey.shade100,
            Colors.blue.shade50,
          ],
        ),
      ),
      child: CustomPaint(painter: _GridPainter()),
    );
  }

  Widget _buildSistemaInteraccion() {
    return Positioned.fill(
      child: MouseRegion(
        cursor: _nodoArrastrado != null
            ? SystemMouseCursors.grabbing
            : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onPanDown: (details) {
            if (_ejecutandoAnimacion) return;

            final localPosition = _convertirPosicionGlobal(
              details.localPosition,
            );
            _procesarClick(localPosition);
          },
          onPanUpdate: (details) {
            if (_ejecutandoAnimacion) return;

            final localPosition = _convertirPosicionGlobal(
              details.localPosition,
            );
            _procesarArrastre(localPosition);
          },
          onPanEnd: (details) {
            _finalizarArrastre();
          },
        ),
      ),
    );
  }

  Offset _convertirPosicionGlobal(Offset globalPosition) {
    final renderBox = context.findRenderObject() as RenderBox;
    return renderBox.globalToLocal(globalPosition);
  }

  List<Widget> _buildOverlays() {
    return [
      if (_nodoSeleccionado != null)
        Positioned(top: 80, left: 16, child: _buildIndicadorSeleccion()),

      if (_modo == 1)
        Positioned(
          bottom: 120,
          left: 16,
          child: _buildIndicadorModo(
            'Modo: Agregar Nodos',
            Colors.green,
            Icons.add_circle,
          ),
        ),

      if (_modo == 2)
        Positioned(
          bottom: 120,
          left: 16,
          child: _buildIndicadorModo(
            'Modo: Eliminar Nodos',
            Colors.red,
            Icons.remove_circle,
          ),
        ),

      if (_modo == 4)
        Positioned(
          bottom: 120,
          left: 16,
          child: _buildIndicadorModo(
            'Modo: Conectar Nodos',
            Colors.orange,
            Icons.link,
          ),
        ),

      // Indicador de estado del grafo
      if (!_esGrafoConexo() && _vNodo.length >= 2)
        Positioned(
          top: 16,
          right: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.9),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.warning, size: 18, color: Colors.white),
                const SizedBox(width: 8),
                const Text(
                  'Grafo no conexo',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }

  Widget _buildIndicadorSeleccion() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.orange.withOpacity(0.95),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.touch_app, size: 18, color: Colors.white),
          const SizedBox(width: 8),
          Text(
            'Nodo ${_nodoSeleccionado! + 1} seleccionado',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _deseleccionarNodo,
            child: const Icon(Icons.close, size: 18, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildIndicadorModo(String texto, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.9),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: Colors.white),
          const SizedBox(width: 8),
          Text(
            texto,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverlayCarga() {
    return Container(
      color: Colors.black54,
      child: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              strokeWidth: 3,
            ),
            SizedBox(height: 20),
            Text(
              'Buscando ruta óptima...',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Ejecutando algoritmo genético mejorado',
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomAppBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.15),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildFilaBotonesSuperior(),
          const SizedBox(height: 16),
          _buildFilaBotonesInferior(),
        ],
      ),
    );
  }

  Widget _buildFilaBotonesSuperior() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _buildBotonModo(
          icon: Icons.add_circle_outlined,
          label: 'Agregar',
          modo: 1,
          color: Colors.green,
        ),
        _buildBotonModo(
          icon: Icons.remove_circle_outlined,
          label: 'Eliminar',
          modo: 2,
          color: Colors.red,
        ),
        _buildBotonModo(
          icon: Icons.link,
          label: 'Conectar',
          modo: 4,
          color: Colors.orange,
        ),
        _buildBotonAccion(
          icon: Icons.auto_fix_high,
          label: 'Auto Conex',
          onTap: _crearConexionesCompletas,
          color: Colors.purple,
        ),
      ],
    );
  }

  Widget _buildFilaBotonesInferior() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _buildBotonAccion(
          icon: Icons.psychology,
          label: 'Resolver TSP',
          onTap: _resolverTSP,
          color: Colors.blue,
        ),
        _buildBotonAccion(
          icon: Icons.animation,
          label: 'Animación',
          onTap: _iniciarAnimacion,
          color: Colors.teal,
        ),
        _buildBotonToggle(
          icon: Icons.straighten,
          label: 'Distancias',
          value: _mostrarDistancias,
          onChanged: _toggleMostrarDistancias,
        ),
        _buildBotonAccion(
          icon: Icons.restart_alt,
          label: 'Limpiar',
          onTap: _mostrarDialogoLimpiar,
          color: Colors.grey,
        ),
      ],
    );
  }

  Widget _buildBotonModo({
    required IconData icon,
    required String label,
    required int modo,
    required Color color,
  }) {
    final bool seleccionado = _modo == modo;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: seleccionado ? color : color.withOpacity(0.1),
            shape: BoxShape.circle,
            border: Border.all(
              color: seleccionado ? color : color.withOpacity(0.4),
              width: seleccionado ? 3 : 2,
            ),
            boxShadow: seleccionado
                ? [
                    BoxShadow(
                      color: color.withOpacity(0.4),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: IconButton(
            onPressed: () => _cambiarModo(modo),
            icon: Icon(
              icon,
              color: seleccionado ? Colors.white : color,
              size: 24,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: seleccionado ? color : Colors.grey.shade700,
          ),
        ),
      ],
    );
  }

  Widget _buildBotonAccion({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required Color color,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.4),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: IconButton(
            onPressed: onTap,
            icon: Icon(icon, color: Colors.white, size: 20),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildBotonToggle({
    required IconData icon,
    required String label,
    required bool value,
    required Function(bool) onChanged,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: value ? Colors.blue : Colors.grey.shade300,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: IconButton(
            onPressed: () => onChanged(!value),
            icon: Icon(
              icon,
              color: value ? Colors.white : Colors.grey.shade600,
              size: 20,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: value ? Colors.blue : Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  Widget _buildFloatingActions() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (_mejorSolucion != null)
          FloatingActionButton.extended(
            onPressed: _mostrarDetallesSolucion,
            backgroundColor: Colors.green,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.emoji_events),
            label: const Text('Ver Solución'),
            heroTag: 'solucion',
          ),
      ],
    );
  }

  // ========== LÓGICA DE INTERACCIÓN ==========

  void _procesarClick(Offset position) {
    final nodoIndex = _buscarNodoEnPosicion(position);

    if (_modo == 1) {
      _agregarNodo(position.dx, position.dy);
    } else if (nodoIndex >= 0) {
      if (_modo == 2) {
        _eliminarNodo(nodoIndex);
      } else {
        _procesarSeleccionNodo(nodoIndex);
      }
    } else {
      _deseleccionarNodo();
    }
  }

  void _procesarSeleccionNodo(int nodoIndex) {
    if (_dobleClickTimer != null &&
        _dobleClickTimer!.isActive &&
        _primerClickNodo == nodoIndex) {
      _dobleClickTimer!.cancel();
      _conectarConDobleClick(nodoIndex);
      return;
    }

    _primerClickNodo = nodoIndex;
    _dobleClickTimer = Timer(const Duration(milliseconds: 400), () {
      _procesarClickSimple(nodoIndex);
    });
  }

  void _procesarClickSimple(int nodoIndex) {
    if (_nodoSeleccionado == null) {
      _seleccionarNodo(nodoIndex);
    } else if (_nodoSeleccionado == nodoIndex) {
      _deseleccionarNodo();
    } else {
      _crearConexion(_nodoSeleccionado!, nodoIndex);
      _deseleccionarNodo();
    }
  }

  void _conectarConDobleClick(int segundoNodo) {
    if (_nodoSeleccionado != null && _nodoSeleccionado != segundoNodo) {
      _crearConexion(_nodoSeleccionado!, segundoNodo);
    }
    _seleccionarNodo(segundoNodo);
  }

  void _procesarArrastre(Offset position) {
    if (_nodoArrastrado == null) {
      final nodoIndex = _buscarNodoEnPosicion(position);
      if (nodoIndex >= 0) {
        _iniciarArrastre(nodoIndex, position);
      }
    } else {
      _moverNodo(_nodoArrastrado!, position.dx, position.dy);
    }
  }

  int _buscarNodoEnPosicion(Offset position) {
    for (int i = _vNodo.length - 1; i >= 0; i--) {
      final distancia = (position - Offset(_vNodo[i].x, _vNodo[i].y)).distance;
      if (distancia < _vNodo[i].radio) {
        return i;
      }
    }
    return -1;
  }

  // ========== OPERACIONES CON NODOS ==========

  void _agregarNodo(double x, double y) {
    final nombre = 'N${_vNodo.length + 1}';
    final color =
        _coloresDisponibles[_vNodo.length % _coloresDisponibles.length];

    _vNodo.add(
      ModeloNodo(
        x: x,
        y: y,
        radio: 30,
        color: color,
        nombre: nombre,
        mensaje: '',
      ),
    );

    _actualizarTodasLasDistancias();
    _mostrarMensaje('Nodo ${_vNodo.length} agregado', tipo: TipoMensaje.exito);
    _solicitarRepintado();
  }

  void _eliminarNodo(int indice) {
    final nombreNodo = _vNodo[indice].nombre;
    _vNodo.removeAt(indice);

    _conexiones.removeWhere(
      (conexion) => conexion.desde == indice || conexion.hasta == indice,
    );

    for (var conexion in _conexiones) {
      if (conexion.desde > indice) conexion.desde--;
      if (conexion.hasta > indice) conexion.hasta--;
    }

    _cacheDistancias.clear();
    _actualizarTodasLasDistancias();
    _limpiarSolucion();
    _mostrarMensaje('Nodo $nombreNodo eliminado', tipo: TipoMensaje.info);
    _solicitarRepintado();
  }

  void _moverNodo(int indice, double x, double y) {
    _vNodo[indice] = _vNodo[indice].copyWith(x: x, y: y);

    // Actualizar solo las conexiones relacionadas con este nodo
    for (var conexion in _conexiones) {
      if (conexion.desde == indice || conexion.hasta == indice) {
        final nuevaDistancia = _calcularDistancia(
          conexion.desde,
          conexion.hasta,
        );
        conexion.distancia = nuevaDistancia;
      }
    }

    _solicitarRepintado();
  }

  void _seleccionarNodo(int indice) {
    _nodoSeleccionado = indice;
    _vNodo[indice] = _vNodo[indice].copyWith(seleccionado: true);
    _solicitarRepintado();
  }

  void _deseleccionarNodo() {
    if (_nodoSeleccionado != null) {
      _vNodo[_nodoSeleccionado!] = _vNodo[_nodoSeleccionado!].copyWith(
        seleccionado: false,
      );
    }
    _nodoSeleccionado = null;
    _conexionTemporal = null;
    _solicitarRepintado();
  }

  void _iniciarArrastre(int indice, Offset position) {
    _nodoArrastrado = indice;
    _vNodo[indice] = _vNodo[indice].copyWith(siendoArrastrado: true);

    if (_nodoSeleccionado != null && _nodoSeleccionado != indice) {
      _conexionTemporal = Conexion(
        desde: _nodoSeleccionado!,
        hasta: indice,
        distancia: _calcularDistancia(_nodoSeleccionado!, indice),
        color: Colors.orange,
        temporal: true,
      );
    }
    _solicitarRepintado();
  }

  void _finalizarArrastre() {
    if (_nodoArrastrado != null) {
      _vNodo[_nodoArrastrado!] = _vNodo[_nodoArrastrado!].copyWith(
        siendoArrastrado: false,
      );
      _nodoArrastrado = null;
      _conexionTemporal = null;
      _solicitarRepintado();
    }
  }

  // ========== OPERACIONES CON CONEXIONES ==========

  void _crearConexion(int desde, int hasta) {
    final existeConexion = _conexiones.any(
      (conexion) =>
          (conexion.desde == desde && conexion.hasta == hasta) ||
          (conexion.desde == hasta && conexion.hasta == desde),
    );

    if (!existeConexion) {
      final distancia = _calcularDistancia(desde, hasta);
      _conexiones.add(
        Conexion(
          desde: desde,
          hasta: hasta,
          distancia: distancia,
          color: Colors.grey.shade600,
        ),
      );
      _mostrarMensaje(
        'Conexión creada: ${distancia.toStringAsFixed(1)} unidades',
        tipo: TipoMensaje.exito,
      );
    } else {
      _mostrarMensaje('Los nodos ya están conectados', tipo: TipoMensaje.info);
    }
    _solicitarRepintado();
  }

  void _crearConexionesCompletas() {
    if (_vNodo.length < 2) {
      _mostrarMensaje('Se necesitan al menos 2 nodos', tipo: TipoMensaje.error);
      return;
    }

    _conexiones.clear();
    for (int i = 0; i < _vNodo.length; i++) {
      for (int j = i + 1; j < _vNodo.length; j++) {
        final distancia = _calcularDistancia(i, j);
        _conexiones.add(
          Conexion(
            desde: i,
            hasta: j,
            distancia: distancia,
            color: Colors.grey.shade600,
          ),
        );
      }
    }
    _mostrarMensaje('Conexiones completas creadas', tipo: TipoMensaje.exito);
    _solicitarRepintado();
  }

  // ========== UTILIDADES ==========

  void _cambiarModo(int nuevoModo) {
    setState(() {
      _modo = _modo == nuevoModo ? -1 : nuevoModo;
      _deseleccionarNodo();
    });
  }

  void _toggleMostrarDistancias(bool value) {
    setState(() {
      _mostrarDistancias = value;
    });
    _solicitarRepintado();
  }

  void _actualizarTodasLasDistancias() {
    _cacheDistancias.clear();
    for (var conexion in _conexiones) {
      final nuevaDistancia = _calcularDistancia(conexion.desde, conexion.hasta);
      conexion.distancia = nuevaDistancia;
    }
  }

  double _calcularDistancia(int desde, int hasta) {
    final nodoDesde = _vNodo[desde];
    final nodoHasta = _vNodo[hasta];
    return sqrt(
      pow(nodoHasta.x - nodoDesde.x, 2) + pow(nodoHasta.y - nodoDesde.y, 2),
    );
  }

  void _limpiarSolucion() {
    _rutaOptima = null;
    _mejorSolucion = null;
    _indiceAnimacion = -1;
    _animacionActiva = false;
    _cacheDistancias.clear();
    _deseleccionarNodo();

    for (var conexion in _conexiones) {
      conexion.esOptima = false;
      conexion.color = Colors.grey.shade600;
    }
    _solicitarRepintado();
  }

  void _solicitarRepintado() {
    if (mounted) {
      _repintadoStream.add(true);
    }
  }

  // ========== DIÁLOGOS Y MENSAJES ==========

  void _mostrarMensaje(
    String mensaje, {
    TipoMensaje tipo = TipoMensaje.info,
    Duration duracion = const Duration(seconds: 3),
  }) {
    Color backgroundColor;
    IconData icon;
    // Lógica de deduplicación / throttling
    final now = DateTime.now();
    if (tipo == TipoMensaje.info || tipo == TipoMensaje.advertencia) {
      if (_ultimoMensaje == mensaje &&
          _ultimoTipoMensaje == tipo &&
          _ultimaHoraMensaje != null &&
          now.difference(_ultimaHoraMensaje!) < _dedupeDuration) {
        if (_debugMode) print('Skipping duplicate message: $mensaje');
        return;
      }
      if (_ultimaHoraMensaje != null &&
          now.difference(_ultimaHoraMensaje!) < _cooldownInfo) {
        if (_debugMode) print('Throttling info message: $mensaje');
        return;
      }
    }

    switch (tipo) {
      case TipoMensaje.exito:
        backgroundColor = Colors.green.shade600;
        icon = Icons.check_circle;
        break;
      case TipoMensaje.error:
        backgroundColor = Colors.red.shade600;
        icon = Icons.error;
        break;
      case TipoMensaje.advertencia:
        backgroundColor = Colors.orange.shade600;
        icon = Icons.warning;
        break;
      case TipoMensaje.info:
        backgroundColor = Colors.blue.shade600;
        icon = Icons.info;
        break;
    }

    // Oculta cualquier SnackBar activo antes de mostrar uno nuevo
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                mensaje,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: backgroundColor,
        duration: duracion,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        action: SnackBarAction(
          label: 'OK',
          textColor: Colors.white,
          onPressed: () {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
          },
        ),
      ),
    );
    // Registrar último mensaje mostrado
    _ultimoMensaje = mensaje;
    _ultimoTipoMensaje = tipo;
    _ultimaHoraMensaje = now;
  }

  void _mostrarDialogoLimpiar() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning, color: Colors.orange),
            SizedBox(width: 12),
            Text('Confirmar Limpieza'),
          ],
        ),
        content: const Text(
          '¿Estás seguro de que quieres limpiar todo?\n'
          'Esta acción eliminará todos los nodos y conexiones.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _limpiarTodo();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Limpiar Todo'),
          ),
        ],
      ),
    );
  }

  void _limpiarTodo() {
    setState(() {
      _vNodo.clear();
      _conexiones.clear();
      _cacheDistancias.clear();
      _limpiarSolucion();
      _modo = -1;
    });
    _mostrarMensaje('Todo limpiado correctamente', tipo: TipoMensaje.info);
  }

  void _mostrarDetallesSolucion() {
    if (_mejorSolucion == null) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.emoji_events, color: Colors.amber),
            SizedBox(width: 12),
            Text('Solución Óptima Encontrada'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetalleSolucion(
                'Distancia Total',
                '${_mejorSolucion!.distanciaTotal.toStringAsFixed(2)} unidades',
              ),
              _buildDetalleSolucion(
                'Generación',
                '${_mejorSolucion!.generacion}',
              ),
              _buildDetalleSolucion(
                'Tiempo de Ejecución',
                '${_mejorSolucion!.tiempoEjecucion.inMilliseconds}ms',
              ),
              _buildDetalleSolucion(
                'Nodos Visitados',
                '${_rutaOptima!.length}',
              ),
              _buildDetalleSolucion(
                'Ruta Válida',
                _esRutaValida(_rutaOptima!) ? 'Sí' : 'No',
              ),
              const SizedBox(height: 16),
              const Text(
                'Ruta Óptima:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),
              Text(
                _rutaOptima!.map((nodo) => 'N${nodo + 1}').join(' → '),
                style: const TextStyle(fontFamily: 'Monospace', fontSize: 12),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _iniciarAnimacion();
            },
            child: const Text('Ver Animación'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetalleSolucion(String titulo, String valor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(
            '$titulo: ',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(valor),
        ],
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.grey.withOpacity(0.08)
      ..strokeWidth = 0.5;

    // Líneas verticales
    for (double x = 0; x < size.width; x += 25) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    // Líneas horizontales
    for (double y = 0; y < size.height; y += 25) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }

    // Puntos de intersección
    final dotPaint = Paint()
      ..color = Colors.grey.withOpacity(0.15)
      ..style = PaintingStyle.fill;

    for (double x = 0; x < size.width; x += 50) {
      for (double y = 0; y < size.height; y += 50) {
        canvas.drawCircle(Offset(x, y), 1, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
