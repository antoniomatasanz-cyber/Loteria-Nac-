import 'package:flutter/material.dart';

/// Pantalla de bienvenida animada tras verificar la huella.
class PresentacionScreen extends StatefulWidget {
  final VoidCallback? onCompletado;
  final Duration duracion;

  const PresentacionScreen({
    super.key,
    this.onCompletado,
    this.duracion = const Duration(seconds: 2, milliseconds: 500),
  });

  @override
  State<PresentacionScreen> createState() => _PresentacionScreenState();
}

class _PresentacionScreenState extends State<PresentacionScreen> {
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(widget.duracion, () {
      if (!mounted) return;
      widget.onCompletado?.call();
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFB300),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.verified_user,
                      size: 16,
                      color: Color(0xFF0B2545),
                    ),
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
