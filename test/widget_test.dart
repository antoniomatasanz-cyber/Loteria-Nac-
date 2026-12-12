import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  void setupValidPin() {
    const sal = 'test-salt';
    final hash = sha256.convert(utf8.encode('$sal:1234')).toString();
    SharedPreferences.setMockInitialValues({
      SeguridadService.pinCredentialKey: '$sal:$hash',
    });
  }

  group('LoteriaService', () {
    test('acepta respuesta de objeto único SELAE y conserva histórico', () async {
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

    test('detecta discrepancia cuando un número online difiere del local', () async {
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

    test('calcularEstadisticas toma el sorteo más reciente como referencia', () {
      final service = LoteriaService(bundle: _FakeAssetBundle(localHistoryJson));
      final sorteos = service.decodificarHistorial(localHistoryJson);
      final stats7Dias = LoteriaService.calcularEstadisticas(sorteos, 7);

      final conteoDigito8 = stats7Dias.firstWhere((e) => e.key == 8).value;
      // 79584 (un '8') + 88050 (dos '8') = 3 veces en los últimos 7 días
      expect(conteoDigito8, 3);
    });
  });

  group('LoteriaNacApp widgets', () {
    testWidgets('crea PIN nuevo cuando no existe credencial previa', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final client = MockClient((_) async => http.Response(localHistoryJson, 200));
      final service = LoteriaService(
        client: client,
        bundle: _FakeAssetBundle(localHistoryJson),
      );

      await tester.pumpWidget(
        LoteriaNacApp(
          loteriaService: service,
          splashDuration: Duration.zero,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Crea tu PIN'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '2468');
      await tester.tap(find.text('GUARDAR PIN'));
      await tester.pumpAndSettle();

      expect(find.text('Confirma tu PIN'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '2468');
      await tester.tap(find.text('CONFIRMAR PIN'));
      await tester.pumpAndSettle();

      expect(find.text('GENERAR'), findsOneWidget);
    });

    testWidgets('historial permite filtrar sorteos por mes', (tester) async {
      setupValidPin();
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
          splashDuration: Duration.zero,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '1234');
      await tester.tap(find.text('CONTINUAR'));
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
      setupValidPin();
      final client = MockClient((_) async => http.Response(localHistoryJson, 200));
      final service = LoteriaService(
        client: client,
        bundle: _FakeAssetBundle(localHistoryJson),
      );

      await tester.pumpWidget(
        LoteriaNacApp(
          loteriaService: service,
          splashDuration: Duration.zero,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '1234');
      await tester.tap(find.text('CONTINUAR'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('GUARDAR'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.bookmarks_outlined));
      await tester.pumpAndSettle();

      expect(find.text('Combinaciones guardadas'), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsOneWidget);
    });
  });
}
