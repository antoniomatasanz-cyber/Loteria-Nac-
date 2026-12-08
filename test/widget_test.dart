import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:loteria_nac/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    const sal = 'test-salt';
    final hash = sha256.convert(utf8.encode('$sal:1234')).toString();
    SharedPreferences.setMockInitialValues({
      'loteria_nac_pin_credential': '$sal:$hash',
    });
  });

  testWidgets('historial permite filtrar sorteos por mes', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const LoteriaNacApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1234');
    await tester.tap(find.text('CONTINUAR'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();
    expect(
      find.text('Fija hasta 3 números con el candado y genera el resto:'),
      findsNothing,
    );

    final filtros = find.byType(DropdownButtonFormField<String>);
    expect(filtros, findsNWidgets(2));
    await tester.tap(filtros.last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('noviembre 2026').last);
    await tester.pumpAndSettle();

    expect(find.text('94343'), findsOneWidget);
    expect(find.text('42289'), findsNothing);
  });
}
