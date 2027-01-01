import 'package:flutter/material.dart';

import '../models/sorteo.dart';

/// Pantalla que muestra las combinaciones guardadas localmente en el dispositivo,
/// cotejadas con los sorteos celebrados el día del guardado o posteriores.
class CombinacionesGuardadasScreen extends StatefulWidget {
  const CombinacionesGuardadasScreen({
    required this.combinaciones,
    required this.fechasGuardado,
    required this.historial,
    required this.onEliminar,
    super.key,
  });

  final List<String> combinaciones;
  final Map<String, String> fechasGuardado;
  final List<Sorteo> historial;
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

  DateTime? _fechaGuardado(String numero) {
    final fechaGuardado = DateTime.tryParse(
      widget.fechasGuardado[numero] ?? '',
    );
    if (fechaGuardado == null) return null;
    return DateTime(
      fechaGuardado.year,
      fechaGuardado.month,
      fechaGuardado.day,
    );
  }

  String _formatearFecha(DateTime fecha) =>
      '${fecha.day.toString().padLeft(2, '0')}/'
      '${fecha.month.toString().padLeft(2, '0')}/${fecha.year}';

  /// Sorteos celebrados el mismo día del guardado o después, del más
  /// reciente al más antiguo.
  List<Sorteo> _sorteosPosteriores(String numero) {
    final guardado = _fechaGuardado(numero);
    if (guardado == null) return const [];
    final posteriores = widget.historial.where((sorteo) {
      final fechaSorteo = DateTime(
        sorteo.fecha.year,
        sorteo.fecha.month,
        sorteo.fecha.day,
      );
      return !fechaSorteo.isBefore(guardado);
    }).toList();
    posteriores.sort((a, b) => b.fecha.compareTo(a.fecha));
    return posteriores;
  }

  /// Posiciones (1-5) donde la combinación coincide con el número sorteado.
  List<int> _posicionesCoincidentes(String combinacion, String sorteado) {
    final posiciones = <int>[];
    for (var i = 0; i < 5; i++) {
      if (combinacion[i] == sorteado[i]) posiciones.add(i + 1);
    }
    return posiciones;
  }

  /// Sorteo posterior en el que la combinación acertó los 5 dígitos, si existe.
  Sorteo? _premio(String numero) {
    for (final sorteo in _sorteosPosteriores(numero)) {
      if (sorteo.numero == numero) return sorteo;
    }
    return null;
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
              'Se guardan en este móvil. Se conservan las últimas 100. '
              'Pulsa una combinación para ver el resultado de cada sorteo posterior.',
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
                      final posteriores = _sorteosPosteriores(numero);
                      final premio = _premio(numero);
                      final guardado = _fechaGuardado(numero);
                      return ExpansionTile(
                        leading: const Icon(
                          Icons.confirmation_number_outlined,
                        ),
                        title: Text(
                          numero,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: premio != null
                            ? Text(
                                'PREMIO: el ${premio.fechaFormateada} · ${premio.tipo}',
                                style: const TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                ),
                              )
                            : Text(
                                'Guardada el '
                                '${guardado != null ? _formatearFecha(guardado) : 'fecha desconocida'} · '
                                '${posteriores.length} sorteos posteriores',
                              ),
                        trailing: IconButton(
                          tooltip: 'Borrar combinación',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _confirmarEliminacion(numero),
                        ),
                        children: [
                          if (posteriores.isEmpty)
                            const ListTile(
                              dense: true,
                              title: Text(
                                'Aún no hay sorteos posteriores a este guardado.',
                              ),
                            )
                          else
                            ...posteriores.map((sorteo) {
                              final exacto = sorteo.numero == numero;
                              final posiciones = _posicionesCoincidentes(
                                numero,
                                sorteo.numero,
                              );
                              final detalle = exacto
                                  ? 'Aciertas los 5 dígitos'
                                  : posiciones.isEmpty
                                  ? 'Sin coincidencias'
                                  : 'Coinciden las posiciones '
                                        '${posiciones.join(', ')}';
                              return ListTile(
                                dense: true,
                                title: Text(
                                  '${sorteo.fechaFormateada} · ${sorteo.numero}',
                                  style: TextStyle(
                                    fontWeight: exacto
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: exacto ? Colors.green[800] : null,
                                  ),
                                ),
                                subtitle: Text('${sorteo.tipo} · $detalle'),
                                trailing: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: exacto
                                        ? Colors.green[700]
                                        : Colors.grey[300],
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    exacto
                                        ? 'PREMIO'
                                        : '${posiciones.length}/5',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: exacto
                                          ? Colors.white
                                          : Colors.black87,
                                    ),
                                  ),
                                ),
                              );
                            }),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
