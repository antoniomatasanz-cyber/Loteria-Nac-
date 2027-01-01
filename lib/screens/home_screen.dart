import 'dart:math';

import 'package:flutter/material.dart';

import '../models/sorteo.dart';
import '../services/loteria_service.dart';
import '../services/seguridad_service.dart';
import '../widgets/estadisticas_tab.dart';
import '../widgets/generador_tab.dart';
import '../widgets/historial_tab.dart';
import 'combinaciones_guardadas_screen.dart';
import 'huella_screen.dart';
import 'presentacion_screen.dart';

/// Pantalla principal que coordina el bloqueo por huella, el generador,
/// las estadísticas de dígitos y el historial cotejado de sorteos.
class HomeScreen extends StatefulWidget {
  final LoteriaService? loteriaService;
  final SeguridadService? seguridadService;
  final Duration splashDuration;

  const HomeScreen({
    super.key,
    this.loteriaService,
    this.seguridadService,
    this.splashDuration = const Duration(seconds: 2, milliseconds: 500),
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final LoteriaService _loteriaService;
  late final SeguridadService _seguridadService;

  List<int?> digitos = List<int?>.filled(5, null);
  List<bool> bloqueados = List.filled(5, false);
  int diasFiltro = 7;
  int _paginaSeleccionada = 0;
  String _mesFiltroHistorial = 'todos';
  bool cargando = true;
  bool enLinea = false;
  String _fuenteCargada = 'Respaldo Local';
  String _estadoCotejo = 'Cotejo en proceso...';
  DateTime? _ultimaVerificacion;
  int _sorteosCotejados = 0;
  bool _coincidenDatos = true;
  bool _seguridadCargando = true;
  bool _autenticando = false;
  bool _fuePausada = false;
  bool _desbloqueado = false;
  bool _mostrarPresentacion = false;
  String? _errorAutenticacion;
  String? _errorSeguridad;
  List<String> combinacionesGuardadas = [];
  Map<String, String> fechasGuardado = {};

  List<Sorteo> historial = [
    Sorteo(
      DateTime(2026, 12, 12),
      '79584',
      tipo: 'Sorteo de Sábado',
    ),
    Sorteo(
      DateTime(2026, 12, 10),
      '88050',
      tipo: 'Sorteo de Jueves',
    ),
    Sorteo(
      DateTime(2026, 12, 06),
      '46448',
      tipo: 'Sorteo Extraordinario Día de la Constitución',
    ),
    Sorteo(
      DateTime(2026, 12, 03),
      '53683',
      tipo: 'Sorteo de Jueves',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loteriaService = widget.loteriaService ?? LoteriaService();
    _seguridadService = widget.seguridadService ?? SeguridadService();
    WidgetsBinding.instance.addObserver(this);
    cargarDatos();
    _cargarDatosLocales();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      if (_autenticando) return;
      _fuePausada = true;
      if (_desbloqueado && mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        setState(() {
          _desbloqueado = false;
          _errorAutenticacion = null;
        });
      }
    } else if (state == AppLifecycleState.resumed && _fuePausada) {
      _fuePausada = false;
      if (!_seguridadCargando &&
          _errorSeguridad == null &&
          !_desbloqueado &&
          !_autenticando) {
        _autenticarConHuella();
      }
    }
  }

  Future<void> _cargarDatosLocales() async {
    try {
      final datos = await _seguridadService.cargarDatosLocales();
      if (!mounted) return;
      setState(() {
        combinacionesGuardadas = datos.combinacionesGuardadas;
        fechasGuardado = datos.fechasGuardado;
        _seguridadCargando = false;
      });
      await _autenticarConHuella();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorSeguridad = 'No se pudieron cargar los datos locales: $error';
        _seguridadCargando = false;
      });
    }
  }

  Future<void> _autenticarConHuella() async {
    if (_autenticando || _desbloqueado || !mounted) return;
    setState(() {
      _autenticando = true;
      _errorAutenticacion = null;
    });

    final resultado = await _seguridadService.autenticarConHuella();
    if (!mounted) return;

    setState(() {
      _autenticando = false;
      if (resultado.autenticado) {
        _desbloqueado = true;
        _mostrarPresentacion = true;
        _errorAutenticacion = null;
      } else if (resultado.mensajeError != null) {
        _errorAutenticacion = resultado.mensajeError;
      }
    });
  }

  Future<void> _guardarCombinacion(String numero) async {
    if (combinacionesGuardadas.contains(numero)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Esa combinación ya está guardada.')),
      );
      return;
    }
    final actualizadas = [
      numero,
      ...combinacionesGuardadas,
    ].take(SeguridadService.maxCombinacionesGuardadas).toList();
    final nuevasFechas = Map<String, String>.from(fechasGuardado)
      ..[numero] = DateTime.now().toIso8601String();
    try {
      await _seguridadService.guardarCombinacionesConFechas(
        actualizadas,
        nuevasFechas,
      );
      if (!mounted) return;
      setState(() {
        combinacionesGuardadas = actualizadas;
        fechasGuardado = nuevasFechas;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Combinación $numero guardada.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo guardar la combinación: $error')),
      );
    }
  }

  Future<void> _eliminarCombinacion(String numero) async {
    final actualizadas = List<String>.from(combinacionesGuardadas)
      ..remove(numero);
    final nuevasFechas = Map<String, String>.from(fechasGuardado)
      ..remove(numero);
    await _seguridadService.guardarCombinacionesConFechas(
      actualizadas,
      nuevasFechas,
    );
    if (mounted) {
      setState(() {
        combinacionesGuardadas = actualizadas;
        fechasGuardado = nuevasFechas;
      });
    }
  }

  Future<void> _abrirCombinacionesGuardadas() {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CombinacionesGuardadasScreen(
          combinaciones: List<String>.from(combinacionesGuardadas),
          fechasGuardado: Map<String, String>.from(fechasGuardado),
          historial: List<Sorteo>.from(historial),
          onEliminar: _eliminarCombinacion,
        ),
      ),
    );
  }

  Future<void> cargarDatos() async {
    if (!mounted) return;
    setState(() {
      cargando = true;
      _estadoCotejo =
          'Cotejando datos con Web Oficial SELAE y fuentes de respaldo...';
    });

    final resultado = await _loteriaService.cargarDatos(
      respaldoInicial: historial,
    );

    if (!mounted) return;
    setState(() {
      if (resultado.sorteos.isNotEmpty) {
        historial = resultado.sorteos;
      }
      _fuenteCargada = resultado.fuenteCargada;
      _estadoCotejo = resultado.estadoCotejo;
      _sorteosCotejados = resultado.sorteosCotejados;
      _coincidenDatos = resultado.coincidenDatos;
      _ultimaVerificacion = resultado.ultimaVerificacion;
      enLinea = resultado.enLinea;
      cargando = false;
    });
  }

  void generarNumero() {
    final random = Random();
    setState(() {
      for (int i = 0; i < 5; i++) {
        if (!bloqueados[i]) {
          digitos[i] = random.nextInt(10);
        }
      }
    });
  }

  void _cambiarDigito(int index, int val) {
    setState(() {
      digitos[index] = val;
      if (!bloqueados[index] && bloqueados.where((b) => b).length < 3) {
        bloqueados[index] = true;
      }
    });
  }

  void toggleBloqueo(int index) {
    final totalBloqueados = bloqueados.where((b) => b).length;
    setState(() {
      if (digitos[index] == null && !bloqueados[index]) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Genera un número antes de fijar un dígito'),
          ),
        );
        return;
      }
      if (bloqueados[index]) {
        bloqueados[index] = false;
      } else if (totalBloqueados < 3) {
        bloqueados[index] = true;
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Máximo 3 números fijados')),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_seguridadCargando) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_errorSeguridad != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Lotería Nacional')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(_errorSeguridad!, textAlign: TextAlign.center),
          ),
        ),
      );
    }
    if (!_desbloqueado) {
      return HuellaScreen(
        autenticando: _autenticando,
        errorAutenticacion: _errorAutenticacion,
        onAutenticar: _autenticarConHuella,
      );
    }
    if (_mostrarPresentacion) {
      return PresentacionScreen(
        duracion: widget.splashDuration,
        onCompletado: () {
          if (!mounted) return;
          setState(() => _mostrarPresentacion = false);
        },
      );
    }

    final stats = LoteriaService.calcularEstadisticas(historial, diasFiltro);
    final numeroActual =
        digitos.every((digito) => digito != null) ? digitos.join() : '';
    final historialOrdenado = List<Sorteo>.from(historial)
      ..sort((a, b) => b.fecha.compareTo(a.fecha));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lotería Nacional'),
        backgroundColor: const Color(0xFF0B2545),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip:
                'Combinaciones guardadas (${combinacionesGuardadas.length})',
            icon: const Icon(Icons.bookmarks_outlined),
            onPressed: _abrirCombinacionesGuardadas,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Chip(
              label: Text(
                enLinea ? 'Online' : 'Local',
                style: const TextStyle(fontSize: 12, color: Colors.white),
              ),
              backgroundColor: enLinea ? Colors.green[700] : Colors.orange[800],
            ),
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: cargarDatos),
        ],
      ),
      body: IndexedStack(
        index: _paginaSeleccionada,
        children: [
          GeneradorTab(
            digitos: digitos,
            bloqueados: bloqueados,
            numeroActual: numeroActual,
            onCambiarDigito: _cambiarDigito,
            onToggleBloqueo: toggleBloqueo,
            onGenerar: generarNumero,
            onGuardar: _guardarCombinacion,
          ),
          EstadisticasTab(
            diasFiltro: diasFiltro,
            cargando: cargando,
            stats: stats,
            onCambiarFiltro: (dias) => setState(() => diasFiltro = dias),
          ),
          HistorialTab(
            historialOrdenado: historialOrdenado,
            mesFiltroHistorial: _mesFiltroHistorial,
            cargando: cargando,
            coincidenDatos: _coincidenDatos,
            estadoCotejo: _estadoCotejo,
            fuenteCargada: _fuenteCargada,
            sorteosCotejados: _sorteosCotejados,
            ultimaVerificacion: _ultimaVerificacion,
            onCotejar: cargarDatos,
            onCambiarFiltro: (filtro) =>
                setState(() => _mesFiltroHistorial = filtro),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _paginaSeleccionada,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (index) =>
            setState(() => _paginaSeleccionada = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.casino_outlined),
            selectedIcon: Icon(Icons.casino),
            label: 'Generar',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Estadísticas',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'Historial',
          ),
        ],
      ),
    );
  }
}
