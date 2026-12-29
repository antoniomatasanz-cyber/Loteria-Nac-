import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DatosSeguridadLocal {
  final List<String> combinacionesGuardadas;

  const DatosSeguridadLocal({required this.combinacionesGuardadas});
}

class ResultadoAutenticacion {
  final bool autenticado;
  final String? mensajeError;

  const ResultadoAutenticacion({required this.autenticado, this.mensajeError});
}

/// Gestiona la autenticación biométrica por huella y las combinaciones
/// guardadas cifradas con Android Keystore (RSA-OAEP + AES-GCM).
class SeguridadService {
  static const String legacyPinCredentialKey = 'loteria_nac_pin_credential';
  static const String combinacionesKey = 'loteria_nac_combinaciones_guardadas';
  static const int maxCombinacionesGuardadas = 100;

  final LocalAuthentication? _auth;
  final FlutterSecureStorage? _secureStorage;

  const SeguridadService({
    LocalAuthentication? auth,
    FlutterSecureStorage? secureStorage,
  }) : _auth = auth,
       _secureStorage = secureStorage;

  FlutterSecureStorage get _storage =>
      _secureStorage ??
      const FlutterSecureStorage(
        aOptions: AndroidOptions(),
      );

  void _validarCombinaciones(List<String> combinaciones) {
    if (combinaciones.any((numero) => !RegExp(r'^\d{5}$').hasMatch(numero))) {
      throw const FormatException(
        'Hay una combinación guardada con un formato no válido.',
      );
    }
  }

  Future<DatosSeguridadLocal> cargarDatosLocales() async {
    final storage = _storage;
    final preferencias = await SharedPreferences.getInstance();
    if (preferencias.containsKey(legacyPinCredentialKey)) {
      await preferencias.remove(legacyPinCredentialKey);
    }

    final cifrado = await storage.read(key: combinacionesKey);
    if (cifrado != null) {
      final decoded = jsonDecode(cifrado);
      if (decoded is! List) {
        throw const FormatException(
          'Los datos cifrados guardados no tienen un formato válido.',
        );
      }
      final guardadas = decoded.map((item) => item.toString()).toList();
      _validarCombinaciones(guardadas);
      return DatosSeguridadLocal(
        combinacionesGuardadas: guardadas
            .take(maxCombinacionesGuardadas)
            .toList(),
      );
    }

    // Migración única desde SharedPreferences sin cifrar hacia Android Keystore.
    final guardadasLegacy =
        preferencias.getStringList(combinacionesKey) ?? <String>[];
    _validarCombinaciones(guardadasLegacy);
    final normalizadas = guardadasLegacy
        .take(maxCombinacionesGuardadas)
        .toList();
    if (normalizadas.isNotEmpty) {
      await storage.write(
        key: combinacionesKey,
        value: jsonEncode(normalizadas),
      );
      await preferencias.remove(combinacionesKey);
    }

    return DatosSeguridadLocal(combinacionesGuardadas: normalizadas);
  }

  Future<ResultadoAutenticacion> autenticarConHuella() async {
    try {
      final auth = _auth ?? LocalAuthentication();
      final soportado = await auth.isDeviceSupported();
      final puedeBiometria = await auth.canCheckBiometrics;
      if (!soportado && !puedeBiometria) {
        return const ResultadoAutenticacion(
          autenticado: false,
          mensajeError:
              'Configura una huella o bloqueo de pantalla en los ajustes del móvil.',
        );
      }

      final autenticado = await auth.authenticate(
        localizedReason:
            'Verifica tu huella para acceder a la Lotería Nacional.',
        persistAcrossBackgrounding: true,
      );

      return ResultadoAutenticacion(
        autenticado: autenticado,
        mensajeError: autenticado
            ? null
            : 'No se pudo verificar la huella. Inténtalo de nuevo.',
      );
    } on LocalAuthException catch (error) {
      return ResultadoAutenticacion(
        autenticado: false,
        mensajeError: _mensajeErrorBiometria(error.code),
      );
    } catch (error) {
      return ResultadoAutenticacion(
        autenticado: false,
        mensajeError: 'No se pudo iniciar la autenticación por huella: $error',
      );
    }
  }

  String? _mensajeErrorBiometria(LocalAuthExceptionCode code) {
    switch (code) {
      case LocalAuthExceptionCode.authInProgress:
        return null;
      case LocalAuthExceptionCode.userCanceled:
        return 'Autenticación cancelada. Pulsa el botón para reintentar.';
      case LocalAuthExceptionCode.systemCanceled:
        return 'Autenticación cancelada por el sistema. Inténtalo de nuevo.';
      case LocalAuthExceptionCode.timeout:
        return 'Tiempo de espera agotado. Inténtalo de nuevo.';
      case LocalAuthExceptionCode.noCredentialsSet:
        return 'Configura una huella o bloqueo de pantalla en los ajustes del móvil.';
      case LocalAuthExceptionCode.noBiometricsEnrolled:
        return 'No tienes ninguna huella registrada en este móvil. Configúrala en Ajustes.';
      case LocalAuthExceptionCode.noBiometricHardware:
        return 'Este dispositivo no tiene sensor de huella compatible.';
      case LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable:
        return 'El sensor de huella no está disponible en este momento.';
      case LocalAuthExceptionCode.temporaryLockout:
        return 'Demasiados intentos fallidos. Espera un momento e inténtalo de nuevo.';
      case LocalAuthExceptionCode.biometricLockout:
        return 'La huella está bloqueada temporalmente. Desbloquea el móvil con tu método habitual.';
      case LocalAuthExceptionCode.uiUnavailable:
        return 'No se pudo mostrar el lector de huella. Inténtalo de nuevo.';
      default:
        return 'No se pudo verificar la huella. Inténtalo de nuevo.';
    }
  }

  Future<void> guardarCombinaciones(List<String> combinaciones) async {
    _validarCombinaciones(combinaciones);
    final normalizadas = combinaciones
        .take(maxCombinacionesGuardadas)
        .toList();
    await _storage.write(
      key: combinacionesKey,
      value: jsonEncode(normalizadas),
    );
    final preferencias = await SharedPreferences.getInstance();
    if (preferencias.containsKey(combinacionesKey)) {
      await preferencias.remove(combinacionesKey);
    }
  }
}
