import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const LoteriaNacApp());

class LoteriaNacApp extends StatelessWidget {
  const LoteriaNacApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lotería Nacional',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0B2545),
          primary: const Color(0xFF0B2545),
          secondary: const Color(0xFFFFB300),
        ),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class PresentacionScreen extends StatefulWidget {
  final VoidCallback? onCompletado;
  const PresentacionScreen({super.key, this.onCompletado});

  @override
  State<PresentacionScreen> createState() => _PresentacionScreenState();
}

class _PresentacionScreenState extends State<PresentacionScreen> {
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(seconds: 2, milliseconds: 500), () {
      if (!mounted) return;
      if (widget.onCompletado != null) {
        widget.onCompletado!();
      } else {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0B2545), Color(0xFF021024)],
          ),
        ),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFFFB300), width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFFB300).withValues(alpha: 0.4),
                      blurRadius: 24,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    'assets/app_icon.png',
                    width: 130,
                    height: 130,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFB300),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.verified_user, size: 16, color: Color(0xFF0B2545)),
                    SizedBox(width: 6),
                    Text(
                      'ACCESO VERIFICADO',
                      style: TextStyle(
                        color: Color(0xFF0B2545),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'LOTERÍA NACIONAL',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Sorteos, estadísticas y tus combinaciones',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 16),
              ),
              const SizedBox(height: 32),
              const CircularProgressIndicator(
                color: Color(0xFFFFB300),
                strokeWidth: 3,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Sorteo {
  final DateTime fecha;
  final String numero;
  final String tipo;
  final String serie;
  final String fraccion;

  Sorteo(
    this.fecha,
    this.numero, {
    this.tipo = 'Sorteo de Sábado',
    this.serie = '',
    this.fraccion = '',
  });

  factory Sorteo.fromJson(Map<String, dynamic> json) {
    final serie = json['serie']?.toString() ?? '';
    final fraccion = json['fraccion']?.toString() ?? '';
    return Sorteo(
      DateTime.parse(json['fecha']),
      json['numero'].toString().padLeft(5, '0'),
      tipo: json['tipo']?.toString() ?? 'Sorteo de Sábado',
      serie: serie.isEmpty ? '' : serie.padLeft(3, '0'),
      fraccion: fraccion.isEmpty ? '' : fraccion.padLeft(2, '0'),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  static const List<String> urlsDatosNube = [
    'https://raw.githubusercontent.com/antoniomatasanz-cyber/Loteria-Nac/main/historial_loteria.json',
    'https://cdn.jsdelivr.net/gh/antoniomatasanz-cyber/Loteria-Nac@main/historial_loteria.json',
  ];
  static const String _pinCredentialKey = 'loteria_nac_pin_credential';
  static const String _combinacionesKey = 'loteria_nac_combinaciones_guardadas';
  static const int _maxCombinacionesGuardadas = 100;
  static const List<String> _nombresMeses = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];
  static const List<String> _tiposSorteo = [
    'Todos',
    'Sorteo de Jueves',
    'Sorteo de Sábado',
    'Sorteo Extraordinario de Navidad',
  ];

  List<int> digitos = List.filled(5, 0);
  List<bool> bloqueados = List.filled(5, false);
  int diasFiltro = 7;
  int _paginaSeleccionada = 0;
  String _tipoFiltroHistorial = 'Todos';
  String _mesFiltroHistorial = 'todos';
  bool cargando = true;
  bool enLinea = false;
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
    Sorteo(DateTime(2026, 12, 05), '65432', tipo: 'Sorteo de Sábado', serie: '088', fraccion: '01'),
    Sorteo(DateTime(2026, 12, 03), '11223', tipo: 'Sorteo de Jueves', serie: '020', fraccion: '02'),
    Sorteo(
      DateTime(2026, 11, 28),
      '94343',
      tipo: 'Sorteo de Sábado',
      serie: '050',
    ),
  ];

  @override
  void initState() {
    super.initState();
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
      final preferencias = await SharedPreferences.getInstance();
      final credencial = preferencias.getString(_pinCredentialKey);
      String? sal;
      String? hash;
      if (credencial != null) {
        final separador = credencial.indexOf(':');
        if (separador <= 0 || separador == credencial.length - 1) {
          throw const FormatException('El PIN guardado no es válido.');
        }
        sal = credencial.substring(0, separador);
        hash = credencial.substring(separador + 1);
        if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(hash)) {
          throw const FormatException('El PIN guardado no es válido.');
        }
      }
      final guardadas =
          preferencias.getStringList(_combinacionesKey) ?? <String>[];
      if (guardadas.any((numero) => !RegExp(r'^\d{5}$').hasMatch(numero))) {
        throw const FormatException(
          'Hay una combinación guardada con un formato no válido.',
        );
      }
      if (!mounted) return;
      setState(() {
        _pinSalt = sal;
        _pinHash = hash;
        _necesitaCrearPin = sal == null;
        combinacionesGuardadas = guardadas
            .take(_maxCombinacionesGuardadas)
            .toList();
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

  String _hashPin(String pin, String sal) {
    return sha256.convert(utf8.encode('$sal:$pin')).toString();
  }

  String _crearSal() {
    final aleatorio = Random.secure();
    return base64UrlEncode(
      List<int>.generate(16, (_) => aleatorio.nextInt(256)),
    );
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

        final preferencias = await SharedPreferences.getInstance();
        final sal = _crearSal();
        final hash = _hashPin(pin, sal);
        if (!await preferencias.setString(_pinCredentialKey, '$sal:$hash')) {
          throw StateError('No se pudo guardar el PIN en este dispositivo.');
        }
        if (!mounted) return;
        setState(() {
          _pinSalt = sal;
          _pinHash = hash;
          _necesitaCrearPin = false;
          _confirmandoPin = false;
          _pinPendiente = null;
          _desbloqueado = true;
          _mostrarPresentacion = true;
          _pinController.clear();
        });
      } else if (_pinSalt != null &&
          _pinHash != null &&
          _hashPin(pin, _pinSalt!) == _pinHash) {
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
    ].take(_maxCombinacionesGuardadas).toList();
    try {
      final preferencias = await SharedPreferences.getInstance();
      if (!await preferencias.setStringList(_combinacionesKey, actualizadas)) {
        throw StateError('No se pudo guardar en este dispositivo.');
      }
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
    final preferencias = await SharedPreferences.getInstance();
    if (!await preferencias.setStringList(_combinacionesKey, actualizadas)) {
      throw StateError('No se pudo borrar la combinación del dispositivo.');
    }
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
    setState(() => cargando = true);
    for (final url in urlsDatosNube) {
      try {
        final response = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 8));
        if (response.statusCode == 200) {
          final sorteos = _decodificarHistorial(response.body);
          if (!mounted) return;
          setState(() {
            historial = sorteos;
            enLinea = true;
            cargando = false;
          });
          return;
        }
      } catch (_) {
        // Continuar intentando con la siguiente fuente en la nube
      }
    }
    try {
      final contenido = await rootBundle.loadString('historial_loteria.json');
      final sorteos = _decodificarHistorial(contenido);
      if (!mounted) return;
      setState(() {
        historial = sorteos;
        enLinea = false;
        cargando = false;
      });
    } catch (errorLocal) {
      if (!mounted) return;
      setState(() {
        enLinea = false;
        cargando = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudieron cargar los resultados: $errorLocal'),
        ),
      );
    }
  }

  List<Sorteo> _decodificarHistorial(String contenido) {
    final decoded = json.decode(contenido);
    if (decoded is! List) {
      throw const FormatException('El historial no tiene formato de lista.');
    }
    final sorteos = decoded.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Hay un sorteo con formato no válido.');
      }
      return Sorteo.fromJson(item);
    }).toList();
    if (sorteos.isEmpty) {
      throw const FormatException('El historial no contiene sorteos.');
    }
    return sorteos;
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

  void toggleBloqueo(int index) {
    int totalBloqueados = bloqueados.where((b) => b).length;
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

  List<MapEntry<int, int>> obtenerEstadisticas() {
    final fechaLimite = DateTime.now().subtract(Duration(days: diasFiltro));
    final filtrados = historial.where(
      (s) => (s.tipo == 'Sorteo de Sábado' || s.tipo == 'Sorteo de Jueves') && s.fecha.isAfter(fechaLimite),
    );
    Map<int, int> conteo = {for (int i = 0; i <= 9; i++) i: 0};

    for (var s in filtrados) {
      for (int i = 0; i < s.numero.length; i++) {
        int? d = int.tryParse(s.numero[i]);
        if (d != null) conteo[d] = (conteo[d] ?? 0) + 1;
      }
    }
    return conteo.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  String _claveMes(DateTime fecha) =>
      '${fecha.year}-${fecha.month.toString().padLeft(2, '0')}';

  String _nombreMes(String clave) {
    final partes = clave.split('-');
    final mes = int.parse(partes[1]);
    return '${_nombresMeses[mes - 1]} ${partes[0]}';
  }

  Widget _buildEstadisticasTab(List<MapEntry<int, int>> stats) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Dígitos más repetidos de Lotería Nacional',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Center(
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 7, label: Text('7 días')),
                ButtonSegment(value: 30, label: Text('1 mes')),
                ButtonSegment(value: 90, label: Text('3 meses')),
              ],
              selected: {diasFiltro},
              onSelectionChanged: (seleccion) =>
                  setState(() => diasFiltro = seleccion.first),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: cargando
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    itemCount: stats.length,
                    itemBuilder: (context, index) {
                      final stat = stats[index];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFF0B2545),
                          foregroundColor: Colors.white,
                          child: Text('${stat.key}'),
                        ),
                        title: Text('Dígito ${stat.key}'),
                        trailing: Text(
                          '${stat.value} veces',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistorialTab(List<Sorteo> historialOrdenado) {
    final meses =
        historialOrdenado
            .map((sorteo) => _claveMes(sorteo.fecha))
            .toSet()
            .toList()
          ..sort((a, b) => b.compareTo(a));
    final mesSeleccionado = meses.contains(_mesFiltroHistorial)
        ? _mesFiltroHistorial
        : 'todos';
    final sorteosFiltrados = historialOrdenado.where((sorteo) {
      final coincideTipo =
          _tipoFiltroHistorial == 'Todos' ||
          sorteo.tipo == _tipoFiltroHistorial;
      final coincideMes =
          mesSeleccionado == 'todos' ||
          _claveMes(sorteo.fecha) == mesSeleccionado;
      return coincideTipo && coincideMes;
    }).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _tipoFiltroHistorial,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Sorteo',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  items: _tiposSorteo
                      .map(
                        (tipo) =>
                            DropdownMenuItem(value: tipo, child: Text(tipo)),
                      )
                      .toList(),
                  onChanged: (tipo) {
                    if (tipo != null) {
                      setState(() => _tipoFiltroHistorial = tipo);
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: mesSeleccionado,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Mes',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: 'todos',
                      child: Text('Todos'),
                    ),
                    ...meses.map(
                      (mes) => DropdownMenuItem(
                        value: mes,
                        child: Text(_nombreMes(mes)),
                      ),
                    ),
                  ],
                  onChanged: (mes) {
                    if (mes != null) {
                      setState(() => _mesFiltroHistorial = mes);
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: cargando
                ? const Center(child: CircularProgressIndicator())
                : sorteosFiltrados.isEmpty
                ? const Center(
                    child: Text('No hay sorteos para estos filtros.'),
                  )
                : ListView.builder(
                    itemCount: sorteosFiltrados.length,
                    itemBuilder: (context, index) {
                      final sorteo = sorteosFiltrados[index];
                      return ListTile(
                        leading: const Icon(Icons.confirmation_number),
                        title: Text(sorteo.tipo),
                        subtitle: Text(
                          '${sorteo.fecha.day.toString().padLeft(2, '0')}/'
                          '${sorteo.fecha.month.toString().padLeft(2, '0')}/'
                          '${sorteo.fecha.year}',
                        ),
                        trailing: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              sorteo.numero,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            if (sorteo.serie.isNotEmpty)
                              Text('Serie ${sorteo.serie}${sorteo.fraccion.isNotEmpty ? ' - Frac ${sorteo.fraccion}' : ''}'),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildGenerador(String numeroActual) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const Text(
            'Fija hasta 3 números con el candado y genera el resto:',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(5, (index) {
              return Column(
                children: [
                  SizedBox(
                    width: 48,
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: bloqueados[index] ? Colors.red : Colors.green,
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: DropdownButton<int>(
                        value: digitos[index],
                        isExpanded: true,
                        iconSize: 14,
                        alignment: Alignment.center,
                        underline: const SizedBox(),
                        items: List.generate(10, (n) {
                          return DropdownMenuItem(
                            value: n,
                            child: Center(
                              child: Text(
                                '$n',
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          );
                        }),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() {
                              digitos[index] = val;
                              if (!bloqueados[index] &&
                                  bloqueados.where((b) => b).length < 3) {
                                bloqueados[index] = true;
                              }
                            });
                          }
                        },
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    height: 40,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      iconSize: 20,
                      icon: Icon(
                        bloqueados[index] ? Icons.lock : Icons.lock_open,
                        color: bloqueados[index] ? Colors.red : Colors.grey,
                      ),
                      onPressed: () => toggleBloqueo(index),
                    ),
                  ),
                ],
              );
            }),
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: generarNumero,
                icon: const Icon(Icons.casino),
                label: const Text('GENERAR'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0B2545),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: numeroActual));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Copiado: $numeroActual')),
                  );
                },
                icon: const Icon(Icons.copy),
                label: const Text('COPIAR'),
              ),
              OutlinedButton.icon(
                onPressed: () => _guardarCombinacion(numeroActual),
                icon: const Icon(Icons.bookmark_add_outlined),
                label: const Text('GUARDAR'),
              ),
            ],
          ),
        ],
      ),
    );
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
      return _buildPantallaPin();
    }
    if (_mostrarPresentacion) {
      return PresentacionScreen(
        onCompletado: () {
          if (!mounted) return;
          setState(() => _mostrarPresentacion = false);
        },
      );
    }

    final stats = obtenerEstadisticas();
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
          _buildGenerador(numeroActual),
          _buildEstadisticasTab(stats),
          _buildHistorialTab(historialOrdenado),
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

  Widget _buildPantallaPin() {
    final titulo = _necesitaCrearPin
        ? (_confirmandoPin ? 'Confirma tu PIN' : 'Crea tu PIN')
        : 'Introduce tu PIN';
    final mensaje = _necesitaCrearPin
        ? 'Elige un PIN de 4 cifras. Se guardará solo en este móvil.'
        : 'Introduce tu PIN de seguridad para acceder a la Lotería Nacional.';

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F4),
      appBar: AppBar(
        title: const Text('Lotería Nacional'),
        centerTitle: true,
        backgroundColor: const Color(0xFF0B2545),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Card(
              elevation: 6,
              shadowColor: Colors.black26,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0B2545), Color(0xFF021024)],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF0B2545).withValues(alpha: 0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                        border: Border.all(color: const Color(0xFFFFB300), width: 2),
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/app_icon.png',
                          width: 80,
                          height: 80,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.lock_outline,
                          size: 24,
                          color: Color(0xFF0B2545),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            titulo,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0B2545),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      mensaje,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.black87, fontSize: 14),
                    ),
                    if (_necesitaCrearPin)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                          'No se puede recuperar si lo olvidas.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: Colors.redAccent),
                        ),
                      ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _pinController,
                      autofocus: true,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 24,
                        letterSpacing: 12,
                        fontWeight: FontWeight.bold,
                      ),
                      textInputAction: TextInputAction.done,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                      onSubmitted: (_) => _procesarPin(),
                      decoration: InputDecoration(
                        labelText: 'PIN (4 cifras)',
                        alignLabelWithHint: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 16,
                          horizontal: 20,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: Color(0xFF0B2545),
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                    if (_errorPin != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _errorPin!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _procesandoPin ? null : _procesarPin,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0B2545),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 2,
                        ),
                        icon: _procesandoPin
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.arrow_forward),
                        label: Text(
                          _procesandoPin
                              ? 'PROCESANDO...'
                              : (_necesitaCrearPin
                                  ? (_confirmandoPin ? 'CONFIRMAR PIN' : 'GUARDAR PIN')
                                  : 'CONTINUAR'),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CombinacionesGuardadasScreen extends StatefulWidget {
  const CombinacionesGuardadasScreen({
    required this.combinaciones,
    required this.onEliminar,
    super.key,
  });

  final List<String> combinaciones;
  final Future<void> Function(String) onEliminar;

  @override
  State<CombinacionesGuardadasScreen> createState() =>
      _CombinacionesGuardadasScreenState();
}

class _CombinacionesGuardadasScreenState
    extends State<CombinacionesGuardadasScreen> {
  late List<String> _combinaciones;

  @override
  void initState() {
    super.initState();
    _combinaciones = List<String>.from(widget.combinaciones);
  }

  Future<void> _confirmarEliminacion(String numero) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Borrar combinación'),
        content: Text(
          '¿Quieres borrar $numero de tus combinaciones guardadas?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCELAR'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('BORRAR'),
          ),
        ],
      ),
    );
    if (confirmado != true) return;

    try {
      await widget.onEliminar(numero);
      if (mounted) setState(() => _combinaciones.remove(numero));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo borrar la combinación: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Combinaciones guardadas')),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'Se guardan en este móvil. Se conservan las últimas 100.',
            ),
          ),
          Expanded(
            child: _combinaciones.isEmpty
                ? const Center(
                    child: Text('Todavía no has guardado combinaciones.'),
                  )
                : ListView.builder(
                    itemCount: _combinaciones.length,
                    itemBuilder: (context, index) {
                      final numero = _combinaciones[index];
                      return ListTile(
                        leading: const Icon(Icons.confirmation_number_outlined),
                        title: Text(
                          numero,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        trailing: IconButton(
                          tooltip: 'Borrar combinación',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _confirmarEliminacion(numero),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
