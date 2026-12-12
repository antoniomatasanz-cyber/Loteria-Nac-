import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DatosSeguridadLocal {
  final String? pinSalt;
  final String? pinHash;
  final List<String> combinacionesGuardadas;

  const DatosSeguridadLocal({
    required this.pinSalt,
    required this.pinHash,
    required this.combinacionesGuardadas,
  });

  bool get necesitaCrearPin => pinSalt == null;
}

/// Gestiona el PIN de acceso (con salt y SHA-256) y las combinaciones
/// guardadas localmente en SharedPreferences.
class SeguridadService {
  static const String pinCredentialKey = 'loteria_nac_pin_credential';
  static const String combinacionesKey = 'loteria_nac_combinaciones_guardadas';
  static const int maxCombinacionesGuardadas = 100;

  Future<DatosSeguridadLocal> cargarDatosLocales() async {
    final preferencias = await SharedPreferences.getInstance();
    final credencial = preferencias.getString(pinCredentialKey);
    String? sal;
    String? hash;
    if (credencial != null) {
      final separador = credencial.indexOf(':');
      if (separador <= 0 || separador == credencial.length - 1) {
        throw const FormatException('El PIN guardado no es válido.');
      }
      sal = credencial.substring(0, separador);
      hash = credencial.substring(separador + 1);
      if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(hash)) {
        throw const FormatException('El PIN guardado no es válido.');
      }
    }

    final guardadas =
        preferencias.getStringList(combinacionesKey) ?? <String>[];
    if (guardadas.any((numero) => !RegExp(r'^\d{5}$').hasMatch(numero))) {
      throw const FormatException(
        'Hay una combinación guardada con un formato no válido.',
      );
    }

    return DatosSeguridadLocal(
      pinSalt: sal,
      pinHash: hash,
      combinacionesGuardadas: guardadas
          .take(maxCombinacionesGuardadas)
          .toList(),
    );
  }

  String hashPin(String pin, String sal) {
    return sha256.convert(utf8.encode('$sal:$pin')).toString();
  }

  String crearSal() {
    final aleatorio = Random.secure();
    return base64UrlEncode(
      List<int>.generate(16, (_) => aleatorio.nextInt(256)),
    );
  }

  Future<({String sal, String hash})> guardarNuevoPin(String pin) async {
    final preferencias = await SharedPreferences.getInstance();
    final sal = crearSal();
    final hash = hashPin(pin, sal);
    if (!await preferencias.setString(pinCredentialKey, '$sal:$hash')) {
      throw StateError('No se pudo guardar el PIN en este dispositivo.');
    }
    return (sal: sal, hash: hash);
  }

  bool verificarPin(String pin, String? sal, String? hash) {
    if (sal == null || hash == null) return false;
    return hashPin(pin, sal) == hash;
  }

  Future<void> guardarCombinaciones(List<String> combinaciones) async {
    final preferencias = await SharedPreferences.getInstance();
    if (!await preferencias.setStringList(combinacionesKey, combinaciones)) {
      throw StateError('No se pudo guardar en este dispositivo.');
    }
  }
}
