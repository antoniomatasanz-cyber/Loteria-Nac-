import 'package:flutter/material.dart';

/// Pantalla que muestra las combinaciones guardadas localmente en el dispositivo.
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
