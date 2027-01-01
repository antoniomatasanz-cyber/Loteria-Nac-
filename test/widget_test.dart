import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:loteria_nac/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAssetBundle extends CachingAssetBundle {
  final String jsonContent;

  _FakeAssetBundle(this.jsonContent);

  @override
  Future<ByteData> load(String key) async {
    final bytes = Uint8List.fromList(utf8.encode(jsonContent));
    return ByteData.sublistView(bytes);
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    return jsonContent;
  }
}

class _InMemorySecureStorage extends FlutterSecureStorage {
  final Map<String, String> _data = {};

  _InMemorySecureStorage();

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    return _data[key];
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      _data.remove(key);
    } else {
      _data[key] = value;
    }
  }
}

class _FakeSeguridadService extends SeguridadService {
  final List<ResultadoAutenticacion> _respuestas;
  int intentos = 0;

  _FakeSeguridadService(this._respuestas, {super.secureStorage});

  @override
  Future<ResultadoAutenticacion> autenticarConHuella() async {
    final index =
        intentos < _respuestas.length ? intentos : _respuestas.length - 1;
    intentos++;
    return _respuestas[index];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const localHistoryJson = '''
[
  {"fecha": "2026-12-12", "numero": "79584", "tipo": "Sorteo de Sábado", "serie": "", "fraccion": ""},
  {"fecha": "2026-12-10", "numero": "88050", "tipo": "Sorteo de Jueves", "serie": "", "fraccion": ""},
  {"fecha": "2026-11-28", "numero": "20578", "tipo": "Sorteo de Sábado", "serie": "", "fraccion": ""},
  {"fecha": "2026-10-01", "numero": "81544", "tipo": "Sorteo de Jueves", "serie": "", "fraccion": ""}
]
''';

  SeguridadService crearSeguridadExitosa() {
    return _FakeSeguridadService(
      const [ResultadoAutenticacion(autenticado: true)],
      secureStorage: _InMemorySecureStorage(),
    );
  }

  group('SeguridadService', () {
    test('migra combinaciones de SharedPreferences a almacenamiento cifrado',
        () async {
      SharedPreferences.setMockInitialValues({
        SeguridadService.legacyPinCredentialKey: 'sal:hash',
        SeguridadService.combinacionesKey: ['12345', '67890'],
      });
      final storage = _InMemorySecureStorage();
      final service = SeguridadService(secureStorage: storage);

      final datos = await service.cargarDatosLocales();
      final prefs = await SharedPreferences.getInstance();

      expect(datos.combinacionesGuardadas, ['12345', '67890']);
      expect(
          prefs.containsKey(SeguridadService.legacyPinCredentialKey), isFalse);
      expect(prefs.containsKey(SeguridadService.combinacionesKey), isFalse);
      expect(
        await storage.read(key: SeguridadService.combinacionesKey),
        jsonEncode(['12345', '67890']),
      );
    });
  });

  group('LoteriaService', () {
    test('acepta respuesta de objeto único SELAE y conserva histórico',
        () async {
      final client = MockClient((request) async {
        if (request.url.host.contains('loteriasyapuestas.es')) {
          return http.Response(
            json.encode({
              'fecha_sorteo': '2026-12-17',
              'primer_premio': '55555',
              'nombre_sorteo': 'Sorteo de Jueves',
            }),
            200,
          );
        }
        return http.Response(localHistoryJson, 200);
      });

      final service = LoteriaService(
        client: client,
        bundle: _FakeAssetBundle(localHistoryJson),
      );
      final resultado = await service.cargarDatos();

      expect(resultado.enLinea, isTrue);
      expect(resultado.coincidenDatos, isTrue);
      expect(resultado.sorteos.length, 5);
      expect(resultado.sorteos.first.numero, '55555');
      expect(resultado.sorteos.any((s) => s.numero == '20578'), isTrue);
    });

    test('detecta discrepancia cuando un número online difiere del local',
        () async {
      final client = MockClient((request) async {
        if (request.url.host.contains('loteriasyapuestas.es')) {
          return http.Response(
            json.encode({
              'fecha_sorteo': '2026-12-12',
              'primer_premio': '99999',
              'nombre_sorteo': 'Sorteo de Sábado',
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final service = LoteriaService(
        client: client,
        bundle: _FakeAssetBundle(localHistoryJson),
      );
      final resultado = await service.cargarDatos();

      expect(resultado.coincidenDatos, isFalse);
      expect(resultado.estadoCotejo, contains('Variación detectada'));
    });

    test('calcularEstadisticas toma el sorteo más reciente como referencia',
        () {
      final service =
          LoteriaService(bundle: _FakeAssetBundle(localHistoryJson));
      final sorteos = service.decodificarHistorial(localHistoryJson);
      final stats7Dias = LoteriaService.calcularEstadisticas(sorteos, 7);

      final conteoDigito8 = stats7Dias.firstWhere((e) => e.key == 8).value;
      // 79584 (un '8') + 88050 (dos '8') = 3 veces en los últimos 7 días
      expect(conteoDigito8, 3);
    });
  });

  group('LoteriaNacApp widgets', () {
    testWidgets('desbloquea con huella automáticamente al abrir la app', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final client =
          MockClient((_) async => http.Response(localHistoryJson, 200));
      final service = LoteriaService(
        client: client,
        bundle: _FakeAssetBundle(localHistoryJson),
      );
      final seguridad = _FakeSeguridadService(
        const [ResultadoAutenticacion(autenticado: true)],
        secureStorage: _InMemorySecureStorage(),
      );

      await tester.pumpWidget(
        LoteriaNacApp(
          loteriaService: service,
          seguridadService: seguridad,
          splashDuration: Duration.zero,
        ),
      );
      await tester.pumpAndSettle();

      expect(seguridad.intentos, 1);
      expect(find.text('GENERAR'), findsOneWidget);
    });

    testWidgets('muestra error y permite reintentar si se cancela la huella', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final client =
          MockClient((_) async => http.Response(localHistoryJson, 200));
      final service = LoteriaService(
        client: client,
        bundle: _FakeAssetBundle(localHistoryJson),
      );
      final seguridad = _FakeSeguridadService(
        const [
          ResultadoAutenticacion(
            autenticado: false,
            mensajeError:
                'Autenticación cancelada. Pulsa el botón para reintentar.',
          ),
          ResultadoAutenticacion(autenticado: true),
        ],
        secureStorage: _InMemorySecureStorage(),
      );

      await tester.pumpWidget(
        LoteriaNacApp(
          loteriaService: service,
          seguridadService: seguridad,
          splashDuration: Duration.zero,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Acceso con huella'), findsOneWidget);
      expect(
        find.text('Autenticación cancelada. Pulsa el botón para reintentar.'),
        findsOneWidget,
      );

      await tester.tap(find.text('DESBLOQUEAR CON HUELLA'));
      await tester.pumpAndSettle();

      expect(seguridad.intentos, 2);
      expect(find.text('GENERAR'), findsOneWidget);
    });

    testWidgets('historial permite filtrar sorteos por mes', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final client = MockClient((request) async {
        if (request.url.host.contains('loteriasyapuestas.es')) {
          return http.Response('Not found', 404);
        }
        return http.Response(localHistoryJson, 200);
      });

      final service = LoteriaService(
        client: client,
        bundle: _FakeAssetBundle(localHistoryJson),
      );

      await tester.pumpWidget(
        LoteriaNacApp(
          loteriaService: service,
          seguridadService: crearSeguridadExitosa(),
          splashDuration: Duration.zero,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Historial'));
      await tester.pumpAndSettle();

      expect(find.text('COTEJO Y VERIFICACIÓN'), findsOneWidget);

      await tester.tap(find.text('1 mes').last);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('20578'),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('20578'), findsOneWidget);
      expect(find.text('81544'), findsNothing);
    });

    testWidgets('permite guardar y ver una combinación en guardadas', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final client =
          MockClient((_) async => http.Response(localHistoryJson, 200));
      final service = LoteriaService(
        client: client,
        bundle: _FakeAssetBundle(localHistoryJson),
      );

      await tester.pumpWidget(
        LoteriaNacApp(
          loteriaService: service,
          seguridadService: crearSeguridadExitosa(),
          splashDuration: Duration.zero,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<DropdownButton<int>>(
              find.byType(DropdownButton<int>).first,
            )
            .value,
        isNull,
      );
      await tester.tap(find.text('GENERAR'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<DropdownButton<int>>(
              find.byType(DropdownButton<int>).first,
            )
            .value,
        isNotNull,
      );
      await tester.tap(find.text('GUARDAR'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.bookmarks_outlined));
      await tester.pumpAndSettle();

      expect(find.text('Combinaciones guardadas'), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsOneWidget);
      expect(find.textContaining('Pendiente'), findsOneWidget);
    });

    testWidgets(
        'muestra premio cuando el primer premio coincide después del guardado',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: CombinacionesGuardadasScreen(
            combinaciones: const ['79584'],
            fechasGuardado: const {
              '79584': '2026-12-01T10:00:00.000',
            },
            historial: [
              Sorteo(
                DateTime(2026, 12, 12),
                '79584',
                tipo: 'Sorteo de Sábado',
              ),
            ],
            onEliminar: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('PREMIO'), findsOneWidget);
      expect(find.textContaining('12/12/2026'), findsOneWidget);
    });
  });
}
