import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Pestaña del generador de números de 5 cifras con hasta 3 dígitos bloqueables.
/// Las casillas empiezan vacías: los números solo aparecen al pulsar GENERAR
/// (o al elegir un dígito manualmente).
class GeneradorTab extends StatelessWidget {
  final List<int?> digitos;
  final List<bool> bloqueados;
  final String numeroActual;
  final void Function(int index, int valor) onCambiarDigito;
  final void Function(int index) onToggleBloqueo;
  final VoidCallback onGenerar;
  final Future<void> Function(String numero) onGuardar;

  const GeneradorTab({
    required this.digitos,
    required this.bloqueados,
    required this.numeroActual,
    required this.onCambiarDigito,
    required this.onToggleBloqueo,
    required this.onGenerar,
    required this.onGuardar,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const Text(
            'Pulsa GENERAR para sortear tu número. Fija hasta 3 dígitos con el candado:',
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
                        hint: const Text(
                          '–',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey,
                          ),
                        ),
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
                            onCambiarDigito(index, val);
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
                      onPressed: () => onToggleBloqueo(index),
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
                onPressed: onGenerar,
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
                onPressed: numeroActual.isEmpty
                    ? null
                    : () {
                        Clipboard.setData(ClipboardData(text: numeroActual));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Copiado: $numeroActual')),
                        );
                      },
                icon: const Icon(Icons.copy),
                label: const Text('COPIAR'),
              ),
              OutlinedButton.icon(
                onPressed:
                    numeroActual.isEmpty ? null : () => onGuardar(numeroActual),
                icon: const Icon(Icons.bookmark_add_outlined),
                label: const Text('GUARDAR'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
