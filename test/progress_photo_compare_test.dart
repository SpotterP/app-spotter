import 'dart:convert';

import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/progress_photos_screen.dart';
import 'package:app_spotter/services/progress_photo_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Un PNG de 1x1 píxel, para que la imagen se pueda pintar
final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhWpEjwAAAABJRU5ErkJggg==');

// Comparar dos fotos de progreso, con la API falsa
void main() {
  late List<Map<String, dynamic>> stored;
  late List<String> calls;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    calls = [];
    stored = [
      for (final d in ['2026-09-15', '2026-12-03', '2026-10-20'])
        {'_id': d, 'date': d, 'contentType': 'image/jpeg', 'createdAt': '${d}T10:00:00.000Z'},
    ];
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        calls.add('$method $path');
        return {'photos': [for (final p in stored) {...p}]};
      },
      httpDownload: (path, {token}) async => _png,
    );
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: auth,
      child: MaterialApp(home: ProgressPhotosScreen(pick: () async => PickedProgressPhoto(bytes: _png, name: 'a.jpg'))),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> enterCompareMode(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Comparar'));
    await tester.pumpAndSettle();
  }

  VoidCallback? confirmAction(WidgetTester tester) => tester.widget<TextButton>(find.widgetWithText(TextButton, 'Comparar')).onPressed;

  testWidgets('elijo dos fotos y las veo una al lado de la otra con su fecha, la más antigua a la izquierda', (tester) async {
    await open(tester);
    await enterCompareMode(tester);

    // Primero toco la de diciembre y luego la de septiembre: el orden de elección no cuenta
    await tester.tap(find.text('3/12/2026'));
    await tester.tap(find.text('15/9/2026'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Comparar'));
    await tester.pumpAndSettle();

    expect(find.text('3/12/2026'), findsOneWidget);
    expect(find.text('15/9/2026'), findsOneWidget);
    expect(find.text('20/10/2026'), findsNothing);
    expect(find.byType(Image), findsNWidgets(2));
    final september = tester.getTopLeft(find.text('15/9/2026'));
    final december = tester.getTopLeft(find.text('3/12/2026'));
    expect(september.dx, lessThan(december.dx));
    expect((september.dy - december.dy).abs(), lessThan(1));
  });

  testWidgets('con una sola foto elegida no se puede comparar', (tester) async {
    await open(tester);
    await enterCompareMode(tester);

    expect(confirmAction(tester), isNull);
    await tester.tap(find.text('3/12/2026'));
    await tester.pumpAndSettle();

    expect(confirmAction(tester), isNull);
    expect(find.byType(Row).evaluate().isNotEmpty, isTrue);
  });

  testWidgets('solo se pueden elegir dos: una tercera no se suma', (tester) async {
    await open(tester);
    await enterCompareMode(tester);

    await tester.tap(find.text('3/12/2026'));
    await tester.tap(find.text('15/9/2026'));
    await tester.tap(find.text('20/10/2026'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Comparar'));
    await tester.pumpAndSettle();

    expect(find.text('20/10/2026'), findsNothing);
    expect(find.byType(Image), findsNWidgets(2));
  });

  testWidgets('al salir del modo comparar se limpia la elección', (tester) async {
    await open(tester);
    await enterCompareMode(tester);
    await tester.tap(find.text('3/12/2026'));
    await tester.tap(find.text('15/9/2026'));
    await tester.pumpAndSettle();
    expect(confirmAction(tester), isNotNull);

    await tester.tap(find.byTooltip('Cancelar'));
    await tester.pumpAndSettle();
    await enterCompareMode(tester);

    expect(confirmAction(tester), isNull);
    expect(find.byTooltip('Borrar foto'), findsNothing);
  });

  testWidgets('con menos de dos fotos no se ofrece comparar', (tester) async {
    stored = [stored.first];
    await open(tester);

    expect(find.byTooltip('Comparar'), findsNothing);
  });
}
