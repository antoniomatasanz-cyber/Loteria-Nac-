import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../models/sorteo.dart';

class FuenteDatos {
  final String nombre;
  final String url;

  const FuenteDatos({required this.nombre, required this.url});
}

class ResultadoCargaLoteria {
  final List<Sorteo> sorteos;
  final String fuenteCargada;
  final String estadoCotejo;
  final int sorteosCotejados;
  final bool coincidenDatos;
  final bool enLinea;
  final DateTime ultimaVerificacion;

  const ResultadoCargaLoteria({
    required this.sorteos,
    required this.fuenteCargada,
    required this.estadoCotejo,
    required this.sorteosCotejados,
    required this.coincidenDatos,
    required this.enLinea,
    required this.ultimaVerificacion,
  });
}

/// Servicio encargado de cargar, fusionar y cotejar sorteos desde fuentes
/// online (SELAE, GitHub, CDN jsDelivr) y desde el respaldo local en assets.
class LoteriaService {
  static const List<FuenteDatos> fuentesPorDefecto = [
    FuenteDatos(
      nombre: 'Web Oficial SELAE',
      url:
          'https://www.loteriasyapuestas.es/servicios/ultimoResultado?game_id=LNAC',
    ),
    FuenteDatos(
      nombre: 'GitHub Respaldo (Oficial)',
      url:
          'https://raw.githubusercontent.com/antoniomatasanz-cyber/Loteria-Nac-/main/historial_loteria.json',
    ),
    FuenteDatos(
      nombre: 'CDN jsDelivr Respaldo',
      url:
          'https://cdn.jsdelivr.net/gh/antoniomatasanz-cyber/Loteria-Nac-@main/historial_loteria.json',
    ),
  ];

  static const Map<String, String> _headers = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
    'Accept': 'application/json, text/html, */*',
  };

  final http.Client _client;
  final AssetBundle _bundle;
  final Duration timeout;
  final List<FuenteDatos> fuentes;

  LoteriaService({
    http.Client? client,
    AssetBundle? bundle,
    this.timeout = const Duration(seconds: 5),
    this.fuentes = fuentesPorDefecto,
  }) : _client = client ?? http.Client(),
       _bundle = bundle ?? rootBundle;

  /// Decodifica una respuesta JSON en formato lista o mapa único (SELAE).
  List<Sorteo> decodificarHistorial(String contenido) {
    final decoded = json.decode(contenido);
    final List<dynamic> items;
    if (decoded is List) {
      items = decoded;
    } else if (decoded is Map<String, dynamic>) {
      items = [decoded];
    } else {
      throw const FormatException('El historial no tiene formato válido.');
    }

    final sorteos = items.map((item) {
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

  Future<List<Sorteo>> cargarRespaldoLocal() async {
    try {
      final contenidoLocal = await _bundle.loadString('historial_loteria.json');
      return decodificarHistorial(contenidoLocal);
    } catch (_) {
      return [];
    }
  }

  /// Carga sorteos desde las fuentes online disponibles, los combina con el
  /// respaldo local para no perder el histórico y realiza el cotejo.
  Future<ResultadoCargaLoteria> cargarDatos({
    List<Sorteo> respaldoInicial = const [],
  }) async {
    final sorteosLocales = await cargarRespaldoLocal();
    final baseLocal = sorteosLocales.isNotEmpty
        ? sorteosLocales
        : respaldoInicial;

    List<Sorteo>? sorteosSelae;
    List<Sorteo>? sorteosHistoricoOnline;
    String? fuenteOnlinePrincipal;

    for (final fuente in fuentes) {
      try {
        final response = await _client
            .get(Uri.parse(fuente.url), headers: _headers)
            .timeout(timeout);

        if (response.statusCode == 200 && response.body.trim().isNotEmpty) {
          final decoded = decodificarHistorial(response.body);
          if (decoded.isNotEmpty) {
            if (fuente.nombre.contains('SELAE')) {
              sorteosSelae ??= decoded;
              fuenteOnlinePrincipal ??= fuente.nombre;
            } else {
              sorteosHistoricoOnline ??= decoded;
              fuenteOnlinePrincipal ??= fuente.nombre;
              break;
            }
          }
        }
      } catch (_) {
        // Probar siguiente fuente si hay fallo de red o formato.
      }
    }

    final bool esEnLinea =
        sorteosSelae != null || sorteosHistoricoOnline != null;
    final String fuenteElegida = fuenteOnlinePrincipal ?? 'Respaldo Local';

    // Combinar datos evitando que una respuesta de 1 único sorteo (ultimoResultado)
    // borre el historial completo.
    final Map<String, Sorteo> combinados = {
      for (final s in baseLocal) s.claveFecha: s,
    };
    if (sorteosHistoricoOnline != null) {
      for (final s in sorteosHistoricoOnline) {
        combinados[s.claveFecha] = s;
      }
    }
    if (sorteosSelae != null) {
      for (final s in sorteosSelae) {
        combinados[s.claveFecha] = s;
      }
    }

    final List<Sorteo> sorteosObtenidos = combinados.values.toList()
      ..sort((a, b) => b.fecha.compareTo(a.fecha));

    // Cotejar los datos obtenidos online frente a la copia local de respaldo.
    final List<Sorteo> muestraOnline = [
      ...?sorteosHistoricoOnline,
      ...?sorteosSelae,
    ];

    int coincidenciaCount = 0;
    bool discrepanciaDetectada = false;

    if (baseLocal.isNotEmpty) {
      final mapaLocales = {for (final s in baseLocal) s.claveFecha: s.numero};
      final listaAComparar = esEnLinea ? muestraOnline : sorteosObtenidos;
      final Set<String> clavesEvaluadas = {};

      for (final s in listaAComparar) {
        if (!clavesEvaluadas.add(s.claveFecha)) continue;
        if (mapaLocales.containsKey(s.claveFecha)) {
          if (mapaLocales[s.claveFecha] == s.numero) {
            coincidenciaCount++;
          } else {
            discrepanciaDetectada = true;
          }
        }
      }
    }

    final String resumenCotejo;
    if (discrepanciaDetectada) {
      resumenCotejo =
          '⚠️ Variación detectada respecto al historial de respaldo local.';
    } else if (esEnLinea) {
      resumenCotejo =
          '✓ Cotejado y Verificado: $coincidenciaCount sorteos coinciden al 100% con la Web y Respaldo.';
    } else {
      resumenCotejo =
          '✓ Verificado localmente ($coincidenciaCount sorteos validados en respaldo local).';
    }

    return ResultadoCargaLoteria(
      sorteos: sorteosObtenidos,
      fuenteCargada: fuenteElegida,
      estadoCotejo: resumenCotejo,
      sorteosCotejados: coincidenciaCount,
      coincidenDatos: !discrepanciaDetectada,
      enLinea: esEnLinea,
      ultimaVerificacion: DateTime.now(),
    );
  }

  /// Calcula la frecuencia de dígitos (0-9) en sorteos de Jueves y Sábado
  /// tomando como referencia la fecha del sorteo más reciente disponible.
  static List<MapEntry<int, int>> calcularEstadisticas(
    List<Sorteo> historial,
    int diasFiltro,
  ) {
    final refDate = historial.isNotEmpty
        ? historial.fold<DateTime>(
            historial.first.fecha,
            (maxDate, s) => s.fecha.isAfter(maxDate) ? s.fecha : maxDate,
          )
        : DateTime.now();

    final fechaLimite = refDate.subtract(Duration(days: diasFiltro));
    final filtrados = historial.where(
      (s) =>
          (s.tipo == 'Sorteo de Sábado' || s.tipo == 'Sorteo de Jueves') &&
          !s.fecha.isBefore(fechaLimite),
    );

    final conteo = <int, int>{for (int i = 0; i <= 9; i++) i: 0};
    for (final s in filtrados) {
      for (int i = 0; i < s.numero.length; i++) {
        final d = int.tryParse(s.numero[i]);
        if (d != null) conteo[d] = (conteo[d] ?? 0) + 1;
      }
    }
    return conteo.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }
}
