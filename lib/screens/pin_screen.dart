import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Pantalla de creación y verificación del PIN de acceso local.
class PinScreen extends StatelessWidget {
  final TextEditingController controller;
  final bool necesitaCrearPin;
  final bool confirmandoPin;
  final bool procesandoPin;
  final String? errorPin;
  final VoidCallback onSubmit;

  const PinScreen({
    required this.controller,
    required this.necesitaCrearPin,
    required this.confirmandoPin,
    required this.procesandoPin,
    required this.errorPin,
    required this.onSubmit,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final titulo = necesitaCrearPin
        ? (confirmandoPin ? 'Confirma tu PIN' : 'Crea tu PIN')
        : 'Introduce tu PIN';
    final mensaje = necesitaCrearPin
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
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
                            color: const Color(
                              0xFF0B2545,
                            ).withValues(alpha: 0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                        border: Border.all(
                          color: const Color(0xFFFFB300),
                          width: 2,
                        ),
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
                      style: const TextStyle(
                        color: Colors.black87,
                        fontSize: 14,
                      ),
                    ),
                    if (necesitaCrearPin)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                          'No se puede recuperar si lo olvidas.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.redAccent,
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: controller,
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
                      onSubmitted: (_) => onSubmit(),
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
                    if (errorPin != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        errorPin!,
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
                        onPressed: procesandoPin ? null : onSubmit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0B2545),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 2,
                        ),
                        icon: procesandoPin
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
                          procesandoPin
                              ? 'PROCESANDO...'
                              : (necesitaCrearPin
                                    ? (confirmandoPin
                                          ? 'CONFIRMAR PIN'
                                          : 'GUARDAR PIN')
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
