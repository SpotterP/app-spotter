### Uso de IA generativa

**Herramienta y modelo utilizado**: Claude Opus 5.6

---

### Prompts

#### Prompt 1:
- **Model**: Claude Opus 5.6
- **Prompt literal**:
  > *"¿Por qué los tests de `app_flow_test.dart` pasan con la API simulada pero fallan con el backend real? ¿Cómo lo arreglo?"*
- **Respuesta de la IA**:
  Por dos cosas que solo pasan con el backend real. El arreglo de cada una va dentro de `if (_e2e)`, para no cambiar los tests normales:
  - **La conexión no se cierra a tiempo**: con la API de verdad la app abre un socket. Al cerrarlo se crea un temporizador de 5 segundos, y Flutter da el test por fallido si queda alguno pendiente al terminar. `tester.pump(const Duration(seconds: 6))` adelanta el reloj del test para que ese temporizador acabe. No espera 6 segundos de verdad, porque el reloj de `testWidgets` es simulado.
  - **Salen dos avisos**: al guardar una serie de 60 kg, el backend real responde que hay un récord y una medalla, y la app enseña un aviso detrás de otro. Hasta que no se pulsa "Genial" en los dos, no se vuelve a la pantalla de entrenar. La API simulada nunca los devuelve.

```dart
Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  // Con la API de verdad, el socket tarda hasta 5 segundos en cerrarse del todo
  if (_e2e) await tester.pump(const Duration(seconds: 6));
}
```

- **Incoherencias detectadas**:
  - El primer intento contra el backend real falló con `A Timer is still pending even after the widget tree was disposed`, aunque la app funcionaba bien.
  - La IA pensó primero que solo salía el aviso de la medalla (`¡Nuevo logro!`). El test volvió a fallar, porque antes sale el del récord (`¡Nuevo récord!`).
- **Solución / Adaptación manual**:
  Se añadió la espera en `closeApp` y se cierran los dos avisos en orden. Los 3 tests del archivo pasan con el backend real y también con la API simulada.

```dart
```
---

#### Prompt 2:
- **Model**: Claude Opus 5.6
- **Prompt literal**:
  > *"¿Por qué el test no encuentra la rutina Pierna en la pantalla de entrenar, si en el backend sí está creada?"*
- **Respuesta de la IA**:
  Porque la pantalla solo enseña en "Hoy toca" las rutinas del día, y en los datos de ejemplo del backend Pierna toca lunes y jueves. Con la API simulada no se notaba, porque ahí Pierna siempre toca hoy. Propuso cambiar el día en `e2e/backend.js`, después de meter los datos y antes de arrancar el servidor:

```js
```
- **Incoherencias detectadas**:
  El test habría pasado los lunes y jueves y fallado los demás días, sin que nadie cambiara el código.
- **Solución / Adaptación manual**:
  Primero se quitan los días a todas las rutinas y luego se pone hoy solo en Pierna, para que no salga otra en su lugar. Se cambia en la base de datos en memoria del test, no en los datos de ejemplo del backend, que usan también los demás.
