import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// La barra de abajo ya no es la NavigationBar de Material: es la píldora flotante de la variante
// Metal, un widget privado (_MetalNavBar) que no se puede buscar por tipo desde los tests. Por eso
// el menú lleva claves públicas (en lib/screens/home_screen.dart) y los tests tocan y miden por
// ellas: nav-bar la barra entera, nav-bar-pill la chapa de metal y nav-<id> cada destino.
const navBarKey = ValueKey<String>('nav-bar');
const navBarPillKey = ValueKey<String>('nav-bar-pill');

// La clave del hueco de un destino: plan, progreso, comidas, perfil, entrenar
ValueKey<String> navSlotKey(String id) => ValueKey<String>('nav-$id');

// Id de cada destino por el icono en reposo con el que se dibuja (el relleno es el elegido).
// Sirve para los tests que recorren las pestañas por icono.
final navTabIds = <IconData, String>{
  Icons.fitness_center_outlined: 'entrenar',
  Icons.calendar_month_outlined: 'plan',
  Icons.bar_chart_outlined: 'progreso',
  Icons.restaurant_outlined: 'comidas',
  Icons.person_outline: 'perfil',
};

// Toca el destino de la barra de abajo y deja el árbol en reposo
Future<void> tapNavTab(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(navSlotKey(id)));
  await tester.pumpAndSettle();
}

// Si ese destino es el elegido. Es el estado que anuncia su Semantics (el mismo que antes daba
// NavigationBar.selectedIndex)
bool isNavSelected(WidgetTester tester, String id) =>
    tester.widget<Semantics>(find.byKey(navSlotKey(id))).properties.selected ?? false;

// Rect de la píldora de metal (sin el hueco del SafeArea de debajo)
Rect navPillRect(WidgetTester tester) => tester.getRect(find.byKey(navBarPillKey));
