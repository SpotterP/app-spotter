# Spotter (app)

App móvil de Spotter hecha en Flutter. Es la base de la app: ahora tiene **cuenta** (registro e inicio de sesión) y **perfil**. Las rutinas y los entrenamientos se irán añadiendo encima.

Usa la API de [backend-spotter](https://github.com/SpotterP/backend-spotter).

## Qué tiene

- **Registro** (`POST /auth/register`): nombre, email, contraseña (mínimo 8 caracteres) y repetir la contraseña. Mientras se escribe, un indicador dice si es débil, media o fuerte y qué le falta (mayúsculas, minúsculas, números, símbolos o más caracteres). Es solo una ayuda: lo único que impide enviar el formulario es tener menos de 8 caracteres, que es lo que exige la API. Si la API rechaza la contraseña, el motivo sale junto al campo. Después hay que iniciar sesión.
- **Login** (`POST /auth/login`): guarda los tokens en el almacenamiento seguro (`flutter_secure_storage`: Keychain en iOS, Keystore en Android) y el usuario en `shared_preferences`, así la sesión sigue al cerrar la app.
- **Recuperar la contraseña**: en el login, "¿Has olvidado la contraseña?" lleva a una pantalla que pide el email (`POST /auth/forgot-password`) y dice lo mismo exista la cuenta o no. Después, "Ya tengo el código" abre la pantalla donde se pega el **código del correo** (vale también pegar el enlace entero) y se elige la contraseña nueva (`POST /auth/reset-password`, con el indicador de fortaleza). Si el código no vale, ya se usó o ha caducado (1 hora), sale junto a su campo. Si va bien, la app vuelve al login con el aviso "Contraseña cambiada".
- **Perfil**: nombre y email del usuario, y botón de cerrar sesión. Desde ahí se puede **editar el perfil** (nombre y email, `PUT /users/me`; si el email ya lo usa otra persona sale el aviso y se queda en la pantalla) y **cambiar la contraseña** (`PUT /users/me/password`: la actual, la nueva dos veces y el indicador de fortaleza; si la actual no es correcta sale junto a su campo y la sesión sigue abierta). Al cambiar la contraseña el servidor cierra todas las sesiones, así que la app vuelve al login con el aviso "Contraseña cambiada".
- **Tema claro y oscuro**: en Perfil se elige entre Claro, Oscuro o Sistema (el del móvil, que es el de por defecto). La elección se guarda en el móvil con `shared_preferences` y se mantiene al cerrar la app (`ThemeProvider`).
- **Esqueleto de carga**: mientras cargan los datos de Rutinas, Calendario, Progreso, Editar rutina y el selector de ejercicios se ve una silueta gris de la pantalla en vez de un círculo girando (paquete `skeletonizer`). Sigue el tema que se elija en Perfil.
- Pantalla principal con barra de abajo: **Entrenar**, **Calendario**, **Progreso** y **Perfil**. Las rutinas están dentro de Entrenar.
- **Plantillas de rutina**: en Entrenar, en el apartado Rutinas, el botón "Desde una plantilla" abre una pantalla con las plantillas (`GET /workout-templates`: full body, empuje, tirón y pierna), cada una con su descripción y sus ejercicios con series y repeticiones. "Copiar a mis rutinas" (`POST /workout-templates/:id/copy`) crea una rutina nueva del usuario, sin días, y vuelve a Entrenar con un aviso y la rutina en la lista para editarla. Si ya hay una rutina con ese nombre, la copia se llama "Empuje (2)". Si falla al copiar, la pantalla sigue abierta con el error y se puede reintentar.
- **Rutinas** (dentro de Entrenar): lista las rutinas del usuario con sus ejercicios, primero las que tocan hoy (`GET /users/me/workouts`), crea una nueva con su nombre (`POST /users/me/workouts`) y, desde el menú de cada una, la edita o borra las que ya no usa, pidiendo confirmación (`DELETE /users/me/workouts/:id`). Al tocar una se abre para **editarla**: cambiar el nombre, añadir ejercicios con el selector, elegir series y repeticiones, cambiar el orden arrastrando, quitar ejercicios y guardar (`PUT /users/me/workouts/:id`).
- **Entrenar**: arriba hay un botón para empezar un entrenamiento vacío y cada rutina tiene su "Empezar rutina"; las asignadas hoy en el calendario salen primero con "Hoy toca". En el entrenamiento se ven los ejercicios con lo previsto, se apuntan las series (repeticiones y peso), se pueden añadir ejercicios con el selector y, al finalizar, se guarda (`POST /users/me/sessions`). La X lo minimiza y "Descartar entrenamiento" lo borra, pidiendo confirmación.
- **Racha semanal**: Progreso enseña las semanas seguidas cumpliendo el objetivo de entrenos y cómo va la semana (`GET /users/me/progress/summary`). El objetivo (de 1 a 7) se cambia en Editar perfil (`PUT /users/me`).
- **Medidas corporales**: en Progreso, debajo del peso, se apuntan pecho, cintura, cadera, brazo y muslo en cm (no hace falta rellenarlas todas), con la gráfica de cada una y borrado (`GET`, `POST` y `DELETE /users/me/body-measurements`).
- **Mis entrenos en el Perfil**: los tres últimos y la lista entera, que carga de 20 en 20 al llegar al final (`GET /users/me/sessions`). Cada uno abre su detalle.
- **Fotos del entrenamiento**: en el detalle se añaden hasta 5 (cámara o galería), se elige si las ves solo tú o también tus amigas y se borran (`/users/me/sessions/:sessionId/photos`).
- **Temporizador de descanso**: abajo del entrenamiento hay un temporizador para el descanso entre series, así no hace falta otra app. Se elige el tiempo con los botones 1:00, 1:30, 2:00 y 3:00 (por defecto 3:00) o con "Otro", que pide minutos y segundos (hasta 60 minutos). Tiene Empezar, Pausa/Seguir, Reiniciar y Cancelar; al acabar vibra y sale "¡Descanso terminado!". Con la opción "Arrancar al terminar una serie" empieza solo al apuntar una serie. El último tiempo elegido y esa opción se guardan en el móvil (`shared_preferences`). La cuenta atrás se calcula con la hora en que acaba, así que sigue bien si se bloquea el móvil unos segundos (`RestTimer`, en `services/rest_timer.dart`).
- **Reloj Wear OS**: la app del reloj (`android/wear/`, tarjeta [#191](https://github.com/SpotterP/app-spotter/issues/191)) enseña el ejercicio que toca, la serie, las repeticiones previstas, el siguiente ejercicio y el descanso. Se cuenta cada repetición con un toque, se marca la serie, se elige el esfuerzo (RPE de 1 a 10) y, si el reloj sabe, se dicta una nota corta; después el descanso arranca solo en el móvil, igual que si la serie se hubiera marcado ahí. El móvil sigue siendo el único que guarda: publica el entreno en curso y apunta lo que llega del reloj con el mismo camino que lo apuntado a mano (así el RPE, la nota y el descanso quedan iguales en los dos). Las series que apunta el reloj sin el móvil cerca se guardan en el reloj y se envían al recuperar la conexión, con un id que evita apuntarlas dos veces.
- **Progreso y estadísticas por ejercicio**: resumen de entrenamientos (`GET /users/me/progress`), historial paginado (`GET /users/me/sessions`) con actualización en tiempo real por Socket.IO (`session:created`) y panel de **estadísticas por ejercicio** (`GET /users/me/progress/exercises/:id`): selector de ejercicio, cifras de peso máximo, mejor serie, volumen total y entrenamientos, gráfica de evolución (peso máximo o volumen, uno a la vez) con tooltip al tocar o arrastrar y vista en tabla. Se vuelven a pedir solas al guardarse un entrenamiento nuevo.
- **Selector de ejercicios** (`ExercisePickerScreen`): elige un ejercicio del catálogo (`GET /exercises`) con buscador por nombre, filtro por categoría y carga de más ejercicios al llegar al final de la lista. Es solo de lectura y se abre desde la edición de una rutina (y, más adelante, desde un entrenamiento).

## Estructura

```
lib/
  config/environment.dart     URL de la API según la plataforma
  models/user.dart            modelo User (fromJson / toJson)
  models/progress.dart        resumen, entrenamientos y estadísticas por ejercicio
  models/workout.dart         modelos Exercise, WorkoutExercise, Workout y WorkoutTemplate
  services/progress_service.dart  resumen, entrenamientos paginados y estadísticas por ejercicio
  services/workout_service.dart  rutinas y ejercicios (rutas protegidas)
  services/rest_timer.dart    temporizador de descanso entre series (cuenta atrás, pausa, tiempo guardado)
  models/watch_workout.dart   lo que el reloj enseña del entreno en curso y lo que manda (contrato del canal 'spotter/watch')
  services/watch_link.dart    el puente con el reloj: publica el estado y apunta las series que llegan del reloj
  ../android/wear/            la app del reloj Wear OS (Kotlin + Compose): contador de repeticiones, RPE, nota y descanso
  widgets/rest_timer_panel.dart  el panel del temporizador dentro del entrenamiento
  widgets/line_chart.dart        gráfica de línea con tooltip
  widgets/exercise_stats_panel.dart  panel de récords y evolución por ejercicio
  utils/chart_math.dart          cálculos de ejes, punto más cercano y reparto de fechas
  services/http_client.dart   función request() para llamar a la API (con token opcional)
  services/auth_service.dart  login y registro
  providers/auth_provider.dart  estado de la sesión (Provider)
  screens/                    login, registro, recuperar contraseña, principal, perfil, editar perfil y cambiar contraseña
  theme/app_colors.dart       colores
  main.dart                   app, rutas (GetX) y AuthGate
```

`AuthGate` enseña el login si no hay sesión y la pantalla principal si la hay; cambia sola al hacer login o logout.

## Entrenar desde el reloj (Wear OS)

La app del reloj vive en `android/wear/` y es una app aparte que se instala en el reloj: no pide cuenta ni red, y todo lo que sabe se lo dice el móvil por el canal de datos de Wear OS (`/spotter/snapshot` para el entreno en curso y `/spotter/command/<id>` para cada serie apuntada). El móvil apunta la serie por el mismo camino que si se hubiera marcado a mano, así el RPE, la nota y el descanso quedan idénticos en los dos.

```bash
# El APK del reloj (con el móvil apareado, `adb -s <reloj> install`)
cd android && ./gradlew :wear:assembleDebug   # build/wear/outputs/apk/debug/wear-debug.apk
```

Lo que apunta el reloj sin el móvil cerca se queda guardado en el reloj y se envía al recuperar la conexión; el id de cada serie evita que se apunte dos veces. El micrófono solo sale en los relojes que saben dictar (si el sistema no tiene reconocimiento de voz, la serie se guarda sin nota).

## Entrenar desde el Apple Watch (a falta del target de Xcode)

El lado del móvil está hecho y compila con el target `Runner`: `AppDelegate.swift` atiende el canal `spotter/watch`, publica el entreno en curso en el contexto de `WatchConnectivity` y apunta las series que llegan del reloj. Lo que apunta el reloj viaja como transferencia pendiente, así que `WatchConnectivity` lo guarda y lo reintenta cuando el móvil vuelve a estar cerca; el id de cada serie evita que se apunte dos veces.

La app del reloj está en `ios/SpotterWatch/` (SwiftUI + `WatchConnectivity`, las mismas pantallas que en Wear OS). **Falta registrarla como target en Xcode**, que no se puede hacer sin macOS:

1. Abrir `ios/Runner.xcworkspace` en Xcode.
2. *File > New > Target > watchOS > App*, nombre `SpotterWatch`, sin tests, y desmarcar la opción de app independiente (va con el móvil).
3. Sustituir los archivos que crea Xcode por los de `ios/SpotterWatch/` (`SpotterWatchApp`, `WatchLink`, `WatchWorkout`, `WatchScreens` e `Info.plist`).
4. En el `Info.plist` del reloj tienen que quedar `WKApplication = true` y `WKCompanionAppBundleIdentifier = com.example.eaSeminari9Flutter`.
5. En el target `Runner`, comprobar que queda la fase **Embed Watch Content** con el producto de `SpotterWatch`.

## Cómo arrancarlo

Hace falta el backend arrancado (puerto 1337) y [Flutter](https://docs.flutter.dev/get-started/install) 3.x.

```bash
flutter pub get
flutter run -d chrome   # en el navegador
flutter run             # en emulador o móvil
```

Usuario de prueba del seed del backend: `user@example.com` / `seminari7`.

Para otra URL de la API: `flutter run --dart-define=API_URL=http://192.168.1.10:1337`

El build de release que arma GitHub toma la URL de la variable `API_URL` del repo (Settings → Secrets and variables → Actions → pestaña Variables), por ejemplo `https://api.tudominio.com`, y la pasa con el mismo `--dart-define`. Si la variable falta, el build se corta: un release sin ella apuntaría a `10.0.2.2` o a `localhost`.

## Entrar con Keycloak (Google y GitHub)

El login enseña "Entrar con Keycloak" si se pasa `KEYCLOAK_URL` (opcionales: `KEYCLOAK_REALM`, `KEYCLOAK_CLIENT_ID`). Abre el navegador del sistema (Authorization Code + PKCE) y vuelve por `spotter://callback`.

En local, con el Keycloak y la API de `backend-spotter` (ver su README) y `KEYCLOAK_URL=http://localhost:8080` en la API:

```bash
# En el emulador o móvil Android, para que "localhost" sea el ordenador
adb reverse tcp:8080 tcp:8080
adb reverse tcp:1337 tcp:1337
flutter run --dart-define=API_URL=http://localhost:1337 --dart-define=KEYCLOAK_URL=http://localhost:8080
```

No uses `10.0.2.2` para Keycloak: el emisor del token no coincidiría con el que espera la API y respondería 401.

"Cerrar sesión" cierra la de Spotter, no la de Keycloak del navegador: el siguiente acceso puede entrar sin pedir la contraseña.

## Probar el recorrido completo

`test/app_flow_test.dart` recorre la app entera como Marta: entra con su cuenta, empieza la rutina Pierna, apunta una serie de sentadilla, termina, cierra y vuelve a abrir la app, y ve su entreno en Progreso y en su detalle. También comprueba que una contraseña mala enseña el error. No hace falta móvil ni emulador:

```bash
flutter test test/app_flow_test.dart
```

Así corre con una API en memoria. Para probarlo contra el backend de verdad (arrancado con el seed, en el puerto 1337):

```bash
flutter test test/app_flow_test.dart --dart-define=E2E=true --dart-define=API_URL=http://localhost:1337
```

Sin arrancar nada a mano, `e2e/backend.js` levanta el backend de verdad en el puerto 1338 con un MongoDB en memoria
y los datos del seed, así que el recorrido se puede probar de una pieza:

```bash
cd ../backend-spotter && npm ci   # una vez
cd ../app-spotter && node e2e/backend.js &
flutter test test/app_flow_test.dart --dart-define=E2E=true --dart-define=API_URL=http://localhost:1338
```

El CI lo hace solo: el job `End-to-end tests` descarga `backend-spotter`, lo arranca con ese script y ejecuta el
recorrido. Si falla, el pull request se queda en rojo. Es el trabajo del Minim 2, que también está contado en
[IA_LOG.md](IA_LOG.md).

## Medir las pulsaciones

En Progreso > Medidas > Pulsaciones se miden con el dedo tapando la cámara de atrás y el flash durante 20 segundos. El resultado se puede guardar en el historial (`/users/me/heart-rate`). Es orientativo, no un dato médico.

- El vídeo se analiza en el móvil (`camera`): de cada fotograma solo queda su color medio, y no se guarda ni se envía. Las cuentas están en `lib/utils/heart_rate_math.dart`.
- Si la señal no es clara, la app lo dice y no da ningún número.
- Hay que probarlo en un móvil de verdad: el emulador no tiene ni flash ni dedo. En el navegador no sale.

## Recordatorio de entreno

En Perfil hay un interruptor "Recordatorio de entreno": al activarlo, el móvil avisa cada semana, a la hora elegida (18:00 por defecto), los días que hay alguna rutina en el Calendario, con el nombre de las rutinas. Son notificaciones locales (`flutter_local_notifications`), sin servidor. Si cambian los días en el Calendario, los avisos se reprograman al abrirlo.

- Si el móvil no deja enviar avisos, la app lo dice y explica dónde darlos. En el navegador no se pueden programar, así que ahí sale un mensaje.
- Los tests (`reminder_*_test.dart`) usan un móvil falso: comprueban qué avisos se programan, no que el sistema los enseñe. Eso solo se ve en un móvil o emulador.
- Android lleva el desugaring y los permisos que pide el plugin (`android/app`). iOS no está configurado ni probado.

## Estadísticas de uso (Matomo)

Si el usuario acepta compartir sus datos de uso, la app avisa a Matomo de cada pantalla que abre (paquete `matomo_tracker`, en `services/usage_tracker.dart`). Solo se manda el nombre fijo de la pantalla, como "Plan" o "Amigos". También se apuntan los ejercicios que se buscan en el selector y no están en el catálogo (Comportamiento > Búsqueda interna), y los entrenamientos que se empiezan, se terminan y se descartan, sin decir qué se ha entrenado (Comportamiento > Eventos). Sin permiso, o sin `MATOMO_URL`, no se manda nada.

Con el Matomo en Docker de `backend-spotter` (rama `minim2-Nikita`, carpeta `matomo`), desde el emulador de Android:

```bash
flutter run --dart-define=MATOMO_URL=http://10.0.2.2:8080 --dart-define=MATOMO_SITE_ID=1
```

Las pantallas salen en Visitantes > Tiempo real, unos 10 segundos después de abrirlas.

Una pantalla nueva se apunta con `UsageTracker.instance.screen('Nombre')` en su `initState`, siempre con un nombre fijo: nunca el de una persona o una rutina.

## Linter y hook de Git

El linter es el de Dart: `flutter analyze` (con las reglas de `flutter_lints`, en `analysis_options.yaml`).

Hay un hook de Git (`.githooks/pre-commit`) que lo pasa antes de cada `git commit` y cancela el commit si encuentra problemas.
Como esta app no usa npm, el hook se activa una sola vez en cada clon:

```bash
git config core.hooksPath .githooks
```

Se puede saltar una vez con `git commit --no-verify`, pero lo normal es arreglar el aviso.

## Token

El access token del backend dura 15 minutos. Las pantallas que llamen a rutas protegidas tienen que usar `AuthProvider.authorizedRequest()`: si la API responde 401, pide un token nuevo con `POST /auth/refresh` y repite la petición; si el refresh token también ha caducado, cierra la sesión y la app vuelve al login.

