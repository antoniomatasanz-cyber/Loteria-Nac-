import 'package:flutter/material.dart';

/// Pestaña de estadísticas de frecuencia de dígitos en sorteos recientes.
class EstadisticasTab extends StatelessWidget {
  final int diasFiltro;
  final bool cargando;
  final List<MapEntry<int, int>> stats;
  final void Function(int dias) onCambiarFiltro;

  const EstadisticasTab({
    required this.diasFiltro,
    required this.cargando,
    required this.stats,
    required this.onCambiarFiltro,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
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
                  onCambiarFiltro(seleccion.first),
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
}
