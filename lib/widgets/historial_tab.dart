import 'package:flutter/material.dart';

import '../models/sorteo.dart';

/// Pestaña con el panel de cotejo y la lista filtrable de sorteos celebrados.
class HistorialTab extends StatelessWidget {
  final List<Sorteo> historialOrdenado;
  final String mesFiltroHistorial;
  final bool cargando;
  final bool coincidenDatos;
  final String estadoCotejo;
  final String fuenteCargada;
  final int sorteosCotejados;
  final DateTime? ultimaVerificacion;
  final VoidCallback onCotejar;
  final void Function(String filtro) onCambiarFiltro;

  const HistorialTab({
    required this.historialOrdenado,
    required this.mesFiltroHistorial,
    required this.cargando,
    required this.coincidenDatos,
    required this.estadoCotejo,
    required this.fuenteCargada,
    required this.sorteosCotejados,
    required this.ultimaVerificacion,
    required this.onCotejar,
    required this.onCambiarFiltro,
    super.key,
  });

  String _formatearHora(DateTime? dt) {
    if (dt == null) return '';
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  List<Sorteo> _filtrarSorteos(String filtroValido) {
    final refDate = historialOrdenado.isNotEmpty
        ? historialOrdenado.fold<DateTime>(
            historialOrdenado.first.fecha,
            (maxDate, s) => s.fecha.isAfter(maxDate) ? s.fecha : maxDate,
          )
        : DateTime.now();

    return historialOrdenado.where((sorteo) {
      if (filtroValido == '1_mes') {
        final limite = refDate.subtract(const Duration(days: 31));
        return !sorteo.fecha.isBefore(limite);
      } else if (filtroValido == '2_meses') {
        final limite = refDate.subtract(const Duration(days: 61));
        return !sorteo.fecha.isBefore(limite);
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtroValido = const [
      'todos',
      '1_mes',
      '2_meses',
    ].contains(mesFiltroHistorial)
        ? mesFiltroHistorial
        : 'todos';
    final sorteosFiltrados = _filtrarSorteos(filtroValido);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        children: [
          _buildPanelCotejo(),
          _buildResumenGeneral(),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'todos',
                  label: Text('Sin fechas', style: TextStyle(fontSize: 11)),
                  icon: Icon(Icons.all_inclusive, size: 16),
                ),
                ButtonSegment(
                  value: '1_mes',
                  label: Text('1 mes', style: TextStyle(fontSize: 11)),
                  icon: Icon(Icons.filter_1, size: 16),
                ),
                ButtonSegment(
                  value: '2_meses',
                  label: Text('2 meses', style: TextStyle(fontSize: 11)),
                  icon: Icon(Icons.filter_2, size: 16),
                ),
              ],
              selected: {filtroValido},
              onSelectionChanged: (newSelection) =>
                  onCambiarFiltro(newSelection.first),
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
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
                    itemBuilder: (context, index) =>
                        _buildSorteoCard(sorteosFiltrados[index]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildPanelCotejo() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B2545), Color(0xFF021024)],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFB300), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.verified_user_rounded,
                color: Color(0xFFFFB300),
                size: 20,
              ),
              const SizedBox(width: 8),
              const Flexible(
                child: Text(
                  'COTEJO Y VERIFICACIÓN',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    letterSpacing: 1,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: coincidenDatos
                      ? const Color(0xFF2E7D32)
                      : Colors.orange[800],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  coincidenDatos ? '✓ COTEJADO' : '⚠️ REVISAR',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            estadoCotejo,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Fuente: $fuenteCargada'
                  '${sorteosCotejados > 0 ? " • $sorteosCotejados validados" : ""}'
                  '${ultimaVerificacion != null ? " • ${_formatearHora(ultimaVerificacion)}" : ""}',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              InkWell(
                onTap: cargando ? null : onCotejar,
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFB300),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.sync_rounded,
                        size: 14,
                        color: Color(0xFF0B2545),
                      ),
                      SizedBox(width: 4),
                      Text(
                        'COTEJAR YA',
                        style: TextStyle(
                          color: Color(0xFF0B2545),
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildResumenGeneral() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0B2545).withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: const Color(0xFF0B2545).withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.stars_rounded,
            color: Color(0xFF0B2545),
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'General de Celebrados',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: Color(0xFF0B2545),
                  ),
                ),
                Text(
                  '${historialOrdenado.length} sorteos totales',
                  style: const TextStyle(fontSize: 10, color: Colors.black54),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSorteoCard(Sorteo sorteo) {
    return Card(
      elevation: 1,
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF0B2545).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.confirmation_number,
                color: Color(0xFF0B2545),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    sorteo.tipo,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        sorteo.fechaFormateada,
                        style: TextStyle(color: Colors.grey[700], fontSize: 13),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.green[50],
                          border: Border.all(color: Colors.green[400]!),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle,
                              size: 10,
                              color: Colors.green[700],
                            ),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                'Cotejado',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green[800],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (sorteo.serie.isNotEmpty)
                        Text(
                          'Serie ${sorteo.serie}${sorteo.fraccion.isNotEmpty ? ' • Frac ${sorteo.fraccion}' : ''}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              sorteo.numero,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 18,
                color: Color(0xFF0B2545),
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
