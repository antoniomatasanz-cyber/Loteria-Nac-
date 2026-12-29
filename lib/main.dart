import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'services/loteria_service.dart';
import 'services/seguridad_service.dart';

export 'models/sorteo.dart';
export 'screens/combinaciones_guardadas_screen.dart';
export 'screens/home_screen.dart';
export 'screens/huella_screen.dart';
export 'screens/presentacion_screen.dart';
export 'services/loteria_service.dart';
export 'services/seguridad_service.dart';

void main() => runApp(const LoteriaNacApp());

class LoteriaNacApp extends StatelessWidget {
  final LoteriaService? loteriaService;
  final SeguridadService? seguridadService;
  final Duration splashDuration;

  const LoteriaNacApp({
    super.key,
    this.loteriaService,
    this.seguridadService,
    this.splashDuration = const Duration(seconds: 2, milliseconds: 500),
  });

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
      home: HomeScreen(
        loteriaService: loteriaService,
        seguridadService: seguridadService,
        splashDuration: splashDuration,
      ),
    );
  }
}
