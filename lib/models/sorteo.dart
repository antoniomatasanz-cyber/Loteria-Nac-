/// Modelo que representa un sorteo de la Lotería Nacional.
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

  /// Clave normalizada YYYY-MM-DD para comparar sorteos por fecha.
  String get claveFecha =>
      '${fecha.year}-${fecha.month.toString().padLeft(2, '0')}-${fecha.day.toString().padLeft(2, '0')}';

  /// Fecha formateada DD/MM/YYYY para mostrar en la interfaz.
  String get fechaFormateada =>
      '${fecha.day.toString().padLeft(2, '0')}/'
      '${fecha.month.toString().padLeft(2, '0')}/'
      '${fecha.year}';

  factory Sorteo.fromJson(Map<String, dynamic> json) {
    final fechaRaw =
        json['fecha']?.toString() ?? json['fecha_sorteo']?.toString() ?? '';
    final fechaParsed = DateTime.tryParse(fechaRaw) ?? DateTime.now();
    final numeroRaw =
        json['numero']?.toString() ??
        json['primer_premio']?.toString() ??
        json['premio_especial']?.toString() ??
        '00000';
    final numero = numeroRaw.replaceAll(RegExp(r'\D'), '').padLeft(5, '0');
    final tipo =
        json['tipo']?.toString() ??
        json['nombre_sorteo']?.toString() ??
        'Sorteo de Lotería Nacional';
    final serie = json['serie']?.toString() ?? '';
    final fraccion = json['fraccion']?.toString() ?? '';
    return Sorteo(
      fechaParsed,
      numero,
      tipo: tipo,
      serie: serie.isEmpty ? '' : serie.padLeft(3, '0'),
      fraccion: fraccion.isEmpty ? '' : fraccion.padLeft(2, '0'),
    );
  }
}
