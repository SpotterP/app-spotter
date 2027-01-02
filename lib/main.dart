import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:regex_ui/regex_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';

import 'providers/auth_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/usage_provider.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/back_to_root_on_logout.dart';
import 'widgets/chrome_card.dart';
import 'widgets/onboarding_gate.dart';
import 'widgets/usage_question.dart';

// Punto de entrada de la app. main() es lo primero que se ejecuta y runApp() pinta el widget raíz.
void main() {
  // Los textos que escribe regex_ui solo (el indicador de la contraseña) salen en español
  RegexLabels.current = RegexLabels.es;
  runApp(const MyApp());
}

// Ajuste responsive de toda la app (app-spotter#264 / S4), sin tocar lib/theme:
//
// 1. La escala de texto del sistema se recorta a un rango seguro. Con la letra del
//    móvil muy grande las pantallas se rompían (textos que desbordaban filas y
//    tarjetas); con la letra muy pequeña se hacía ilegible. El recorte se aplica en
//    el builder de la app, así que alcanza a todas las pantallas y diálogos.
// 2. En pantallas anchas (tabletas y landscape en web) el contenido no se estira a
//    todo el ancho: se limita y se centra. Los móviles (<= 640 px) siguen a ancho
//    completo. El resto de MediaQuery (padding, viewPadding, tamaño) se conserva tal
//    cual, así los SafeArea siguen respetando el notch y el indicador de inicio.
class SpotterResponsiveLayout extends StatelessWidget {
  final Widget child;

  const SpotterResponsiveLayout({super.key, required this.child});

  // A partir de este ancho el contenido se limita y se centra en vez de Ocupar todo
  static const double maxContentWidth = 640;
  // La escala de texto del sistema se recorta a este rango para toda la app
  static const double minTextScale = 0.85;
  static const double maxTextScale = 1.25;

  @override
  Widget build(BuildContext context) {
    // MediaQuery.withClampedTextScaling solo toca el textScaler: el resto de datos
    // (padding, viewPadding, size) pasa intacto a las pantallas
    final content = MediaQuery.withClampedTextScaling(
      minScaleFactor: minTextScale,
      maxScaleFactor: maxTextScale,
      child: child,
    );

    final width = MediaQuery.of(context).size.width;
    if (width <= maxContentWidth) return content;

    // Pantalla ancha: el contenido vive en una franja centrada de como mucho 640 px.
    // El fondo sigue ocupando la pantalla entera, con el mismo color de superficie
    // que usa el tema, para que no se vea un borde de otro color a los lados
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxContentWidth),
          child: content,
        ),
      ),
    );
  }
}

class MyApp extends StatelessWidget {
  // La sesión con la que arranca la app. Normalmente no se pasa y se crea la de verdad; los tests de recorrido
  // le pasan una con su propia API (o la de verdad apuntando a un backend de pruebas)
  final AuthProvider? auth;

  const MyApp({super.key, this.auth});

  @override
  Widget build(BuildContext context) {
    // MultiProvider deja disponibles para toda la app el AuthProvider (la sesión), el ThemeProvider
    // (el tema elegido) y el UsageProvider (si se comparten los datos de uso). Los ".." llaman a
    // loadSession, loadTheme y loadChoice nada más crearlos, para leer lo que se guardó la última vez.
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => (auth ?? AuthProvider())..loadSession()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()..loadTheme()),
        ChangeNotifierProvider(create: (_) => UsageProvider()..loadChoice()),
      ],
      // Consumer vuelve a pintar la app cada vez que el usuario cambia de tema
      child: Consumer<ThemeProvider>(
        // GetMaterialApp = MaterialApp de GetX. Añade las rutas con nombre
        builder: (_, themeProvider, __) => GetMaterialApp(
          title: 'Spotter',
          debugShowCheckedModeBanner: false,
          // Los textos que trae Material (el selector de hora de suplementos, la flecha de
          // volver, cancelar/aceptar, los menús de copiar/pegar) salen en español y no en
          // inglés (app-spotter#351). La app es solo en español: con un único locale
          // admitido, cualquier dispositivo acaba resolviéndolo a español
          localizationsDelegates: const [
            // El paquete flutter_localizations viene del SDK y este Flutter lo marca como
            // obsoleto (avisa en todo el repo): se silencia para no sumar incidencias nuevas
            // ignore: deprecated_member_use
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            // ignore: deprecated_member_use
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('es', 'ES')],
          // Tema claro y tema oscuro del tema visual elegido (Cromo, Neón, Pastel u Océano), con los
          // colores y las letras de Spotter (lib/theme/app_theme.dart).
          // themeMode dice cuál se usa: el elegido o el del móvil
          theme: AppTheme.theme(themeProvider.visualTheme, Brightness.light),
          darkTheme: AppTheme.theme(themeProvider.visualTheme, Brightness.dark),
          themeMode: themeProvider.mode,
          // Le dice a Skeletonizer (el esqueleto que se ve mientras cargan los datos) qué tema usar. Sin
          // esto usaría siempre el del móvil, aunque el usuario haya elegido otro en Perfil.
          // En "Sistema" se deja en null y entonces sí usa el del móvil
          builder: (_, child) => SkeletonizerConfig(
            data: SkeletonizerConfigData(
              brightness: switch (themeProvider.mode) {
                ThemeMode.light => Brightness.light,
                ThemeMode.dark => Brightness.dark,
                ThemeMode.system => null,
              },
            ),
            child: SpotterResponsiveLayout(child: child!),
          ),
          // Pantalla de inicio: depende de si hay sesión o no
          home: const AuthGate(),
          getPages: [
            GetPage(name: '/register', page: () => const RegisterScreen()),
          ],
        ),
      ),
    );
  }
}

// Decide qué pantalla enseñar: cargando, login (sin sesión) o principal (con sesión).
// Como escucha al AuthProvider, cambia sola al hacer login o logout.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (auth.starting) {
      // Mientras se lee la sesión guardada se ve la forma de la pantalla que va a venir, gris,
      // en vez de un círculo girando sobre el vacío. Skeletonizer es el mismo paquete que usan
      // las demás pantallas: pinta el contenido real como esqueleto.
      return const Scaffold(
        body: Skeletonizer(enabled: true, child: StartingSkeleton()),
      );
    }

    return BackToRootOnLogout(
      loggedIn: auth.isLoggedIn,
      child: auth.isLoggedIn ? const OnboardingGate(child: UsageQuestion(child: HomeScreen())) : const LoginScreen(),
    );
  }
}

// Forma aproximada de la pantalla de inicio mientras se lee la sesión guardada: un título y unas
// tarjetas con el mismo aire que las listas de la app. El texto es de mentira, Skeletonizer lo tapa.
class StartingSkeleton extends StatelessWidget {
  const StartingSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Cargando', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        for (var i = 0; i < 4; i++) ...[
          const ChromeCard(
            child: ListTile(
              title: Text('Entrenamiento'),
              subtitle: Text('Hace un rato'),
              trailing: Icon(Icons.chevron_right),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
