import 'dart:math';

import 'package:flutter/material.dart';

import '../models/sorteo.dart';
import '../services/loteria_service.dart';
import '../services/seguridad_service.dart';
import '../widgets/estadisticas_tab.dart';
import '../widgets/generador_tab.dart';
import '../widgets/historial_tab.dart';
import 'combinaciones_guardadas_screen.dart';
import 'pin_screen.dart';
import 'presentacion_screen.dart';

/// Pantalla principal que coordina el bloqueo por PIN, el generador,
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

  List<int> digitos = List.filled(5, 0);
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
  bool _necesitaCrearPin = false;
  bool _confirmandoPin = false;
  bool _procesandoPin = false;
  bool _desbloqueado = false;
  bool _mostrarPresentacion = false;
  String? _pinSalt;
  String? _pinHash;
  String? _pinPendiente;
  String? _errorPin;
  String? _errorSeguridad;
  final TextEditingController _pinController = TextEditingController();
  List<String> combinacionesGuardadas = [];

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
    generarNumero();
    cargarDatos();
    _cargarDatosLocales();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pinController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused &&
        (_desbloqueado || _pinController.text.isNotEmpty || _confirmandoPin)) {
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
      setState(() {
        _desbloqueado = false;
        _pinController.clear();
        _errorPin = null;
        if (_necesitaCrearPin) {
          _confirmandoPin = false;
          _pinPendiente = null;
        }
      });
    }
  }

  Future<void> _cargarDatosLocales() async {
    try {
      final datos = await _seguridadService.cargarDatosLocales();
      if (!mounted) return;
      setState(() {
        _pinSalt = datos.pinSalt;
        _pinHash = datos.pinHash;
        _necesitaCrearPin = datos.necesitaCrearPin;
        combinacionesGuardadas = datos.combinacionesGuardadas;
        _seguridadCargando = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorSeguridad = 'No se pudieron cargar los datos locales: $error';
        _seguridadCargando = false;
      });
    }
  }

  Future<void> _procesarPin() async {
    if (_procesandoPin) return;
    final pin = _pinController.text;
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      setState(() => _errorPin = 'El PIN debe tener exactamente 4 cifras.');
      return;
    }

    setState(() {
      _procesandoPin = true;
      _errorPin = null;
    });

    try {
      if (_necesitaCrearPin) {
        if (!_confirmandoPin) {
          setState(() {
            _pinPendiente = pin;
            _confirmandoPin = true;
            _pinController.clear();
          });
          return;
        }
        if (pin != _pinPendiente) {
          setState(() {
            _pinPendiente = null;
            _confirmandoPin = false;
            _pinController.clear();
            _errorPin = 'Los PIN no coinciden. Inténtalo de nuevo.';
          });
          return;
        }

        final credencial = await _seguridadService.guardarNuevoPin(pin);
        if (!mounted) return;
        setState(() {
          _pinSalt = credencial.sal;
          _pinHash = credencial.hash;
          _necesitaCrearPin = false;
          _confirmandoPin = false;
          _pinPendiente = null;
          _desbloqueado = true;
          _mostrarPresentacion = true;
          _pinController.clear();
        });
      } else if (_seguridadService.verificarPin(pin, _pinSalt, _pinHash)) {
        setState(() {
          _desbloqueado = true;
          _mostrarPresentacion = true;
          _pinController.clear();
        });
      } else {
        setState(() {
          _pinController.clear();
          _errorPin = 'PIN incorrecto.';
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorPin = 'No se pudo guardar el PIN: $error');
    } finally {
      if (mounted) setState(() => _procesandoPin = false);
    }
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
    try {
      await _seguridadService.guardarCombinaciones(actualizadas);
      if (!mounted) return;
      setState(() => combinacionesGuardadas = actualizadas);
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
    await _seguridadService.guardarCombinaciones(actualizadas);
    if (mounted) setState(() => combinacionesGuardadas = actualizadas);
  }

  Future<void> _abrirCombinacionesGuardadas() {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CombinacionesGuardadasScreen(
          combinaciones: List<String>.from(combinacionesGuardadas),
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
      return PinScreen(
        controller: _pinController,
        necesitaCrearPin: _necesitaCrearPin,
        confirmandoPin: _confirmandoPin,
        procesandoPin: _procesandoPin,
        errorPin: _errorPin,
        onSubmit: _procesarPin,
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
    final numeroActual = digitos.join();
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
