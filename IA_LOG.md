### Uso de IA generativa

**Herramienta y modelo utilizado**: Claude Opus 5.6

---

### Prompts

#### Prompt 1:
- **Model**: Claude Opus 5.6
- **Prompt literal**:
  > *"¿Cómo se hace el login con Keycloak en una app Flutter usando el navegador del sistema? ¿Cómo vuelve la app a recibir la respuesta?"*
- **Respuesta de la IA**:
  Que para PKCE hay que abrir la URL de autorización en el navegador del sistema, no en un WebView, y registrar un esquema propio para que Keycloak devuelva el `code` a la app. Flutter llama a `flutter_web_auth_2`, que espera la vuelta con `spotter://callback?code=...&state=...`. Después la app canjea el code por el access token y lo manda a `POST /auth/keycloak`.
- **Incoherencias detectadas**:
  La primera propuesta usaba un WebView integrado y guardaba el token. Con el navegador del sistema se aprovecha la sesión de Google o GitHub que ya tenga el móvil, y el access token de Keycloak no debe guardarse: la app guarda la sesión que le devuelve la API.
- **Solución / Adaptación manual**:
  Se añadieron `flutter_web_auth_2` y `crypto` a `pubspec.yaml`, y el flujo en `lib/services/keycloak_sign_in_service.dart`. El token de Keycloak solo se usa para pedir la sesión de Spotter y se descarta.

---

#### Prompt 2:
- **Model**: Claude Opus 5.6
- **Prompt literal**:
  > *"¿Cómo genero el code_verifier y el code_challenge en Dart? ¿Qué formato tiene que tener el base64?"*
- **Respuesta de la IA**:
  Que el verifier se genera con `Random.secure()` y caracteres seguros para URL (por ejemplo 64 bytes en base64url), y el challenge es el SHA-256 en base64url sin `=`. Hay que usar base64url, no base64 normal, porque `+`, `/` y `=` rompen la query.
- **Incoherencias detectadas**:
  El primer fragmento usaba `base64Url.encode` sin quitar el relleno. Keycloak aceptaba algunos valores pero rechazaba otros; además el primer código comparaba el `state` sin comprobar que hubiera llegado.
- **Solución / Adaptación manual**:
  Se quita el relleno con `replaceAll('=', '')`. Si el `state` no coincide con el que salió de la app, se devuelve `null` y no se canjea nada. Se añadieron tests para el formato del challenge y la vuelta con state distinto.

---

#### Prompt 3:
- **Model**: Claude Opus 5.6
- **Prompt literal**:
  > *"¿Qué hay que poner en AndroidManifest.xml y en el realm de Keycloak para que Android vuelva a la app con spotter://callback?"*
- **Respuesta de la IA**:
  Que hace falta un `<intent-filter>` con acción `VIEW`, categoría `DEFAULT` y `BROWSABLE` y un `data` con `scheme="spotter"` y `host="callback"`. En Keycloak, `spotter://callback` tiene que estar en Valid Redirect URIs del cliente de la app. Si se usa `https` habría que configurar App Links y `assetlinks.json`.
- **Incoherencias detectadas**:
  La IA propuso primero un enlace `https://spotter.app/callback`, que en Android necesita verificación de dominio. Para la entrega no hay dominio configurado; el esquema propio funciona sin esa infraestructura.
- **Solución / Adaptación manual**:
  Se añadió el intent-filter al `AndroidManifest.xml` y el redirect URI al realm. En el servicio se comprueba que la URL de vuelta tiene el esquema y el host esperados antes de leer el `code`.

---

#### Prompt 4:
- **Model**: Claude Opus 5.6
- **Prompt literal**:
  > *"¿Cómo paso la URL de Keycloak y la de la API al build de release de Flutter sin hardcodearlas en el código?"*
- **Respuesta de la IA**:
  Que se usan `--dart-define` al compilar y `String.fromEnvironment` en Dart. En GitHub Actions se pasan desde el workflow, y si llegan vacías se pueden usar valores por defecto para el realm de Spotter en local.
- **Incoherencias detectadas**:
  El primer workflow solo pasaba las variables al job de Android y no al de iOS. También se colaban valores de `localhost` en el build de release.
- **Solución / Adaptación manual**:
  Se pasan `KEYCLOAK_URL` y `API_URL` a los dos builds del workflow de release y se leen con `String.fromEnvironment`. `environment.dart` centraliza las URLs y permite override en tests. Sin `KEYCLOAK_URL` el botón no se muestra.

---

#### Prompt 5:
- **Model**: Claude Opus 5.6
- **Prompt literal**:
  > *"¿Cómo pruebo el botón de Keycloak en Flutter sin abrir el navegador de verdad ni tener Keycloak levantado?"*
- **Respuesta de la IA**:
  Que se puede inyectar en el servicio una función que haga de vuelta del navegador, igual que ya se hace con Google. Así el test simula que Marta vuelve con un code o que cancela, y se comprueba que el botón aparece solo con `KEYCLOAK_URL` y que el error se muestra en la pantalla.
- **Incoherencias detectadas**:
  La IA propuso mockear el plugin de `flutter_web_auth_2` con un `MethodChannel`. Es más frágil y no deja probar la lógica del `state` ni del canje.
- **Solución / Adaptación manual**:
  El servicio acepta un callback de prueba como el de Google y el proveedor usa el flujo real. `test/keycloak_login_test.dart` cubre login correcto, cancelación, error de la API, sin URL y botón visible. Los 8 tests pasan.

---
