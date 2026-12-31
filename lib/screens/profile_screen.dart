import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/usage_provider.dart';
import '../services/avatar_picker.dart';
import '../services/export_service.dart';
import '../services/http_client.dart';
import '../services/import_service.dart';
import '../services/local_reminder_notifier.dart';
import '../services/friend_service.dart';
import '../services/progress_service.dart';
import '../services/reminder_service.dart';
import '../services/health_sync_service.dart';
import '../services/strava_service.dart';
import '../services/spotify_sign_in_service.dart';
import '../services/workout_service.dart';
import '../utils/avatar_image.dart';
import '../utils/initials.dart';
import '../widgets/profile_shortcuts.dart';
import '../widgets/profile_stats.dart';
import '../widgets/reminder_card.dart';
import '../widgets/health_card.dart';
import '../widgets/music_card.dart';
import '../widgets/strava_card.dart';
import '../widgets/theme_mode_picker.dart';
import '../widgets/visual_theme_picker.dart';
import 'change_password_screen.dart';
import 'delete_account_screen.dart';
import 'friends_screen.dart';
import 'groups_screen.dart';
import 'my_sessions_screen.dart';
import 'onboarding_screen.dart';
import 'profile_edit_screen.dart';
import 'supplements_screen.dart';
import '../widgets/chrome_card.dart';
import '../widgets/chrome_scaffold.dart';

// Pantalla de perfil: enseña el nombre y el email del usuario, deja editarlos y cambiar la contraseña, y cerrar la sesión.
// Al abrirla pide los datos a la API (GET /users/me).
// Tocando la foto se elige otra de la galería o se quita (PUT y DELETE /users/me/avatar). Sin foto se ven las iniciales.
class ProfileScreen extends StatefulWidget {
  // Cómo se elige la foto. Por defecto, la galería del móvil; los tests ponen la suya
  final AvatarPicker? pickAvatar;
  // El recordatorio de entreno. Por defecto usa los avisos del móvil; los tests ponen uno falso
  final ReminderService? reminders;
  // Cómo se entrega el archivo con los datos. Por defecto, el menú de compartir del móvil; los tests ponen el suyo
  final FileSharer? shareFile;
  // Cómo se elige el archivo a importar. Por defecto, el selector de archivos del móvil; los tests ponen el suyo
  final ImportPicker? pickImport;
  // Cómo se abre Strava al conectar la cuenta. Por defecto, el navegador del móvil; los tests ponen el suyo
  final StravaBrowser? stravaBrowser;
  // Cómo se abre Spotify al conectar la cuenta de música. Por defecto, el navegador del móvil; los tests ponen el suyo
  final SpotifyBrowser? musicBrowser;
  // El servicio de Health Connect / Apple Salud. Por defecto, el real; los tests ponen uno falso
  final HealthSyncService? healthService;

  // Sube cuando hay un cambio de datos que afecta a esta pestaña (entrenos terminados
  // o comidas apuntadas en otras pestañas): al cambiar se piden otra vez las cifras
  final int reload;

  const ProfileScreen({super.key, this.reload = 0, this.pickAvatar, this.reminders, this.shareFile, this.pickImport, this.stravaBrowser, this.musicBrowser, this.healthService});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // true mientras se sube o se quita la foto
  bool _savingPhoto = false;
  // true mientras se descargan los datos
  bool _downloading = false;
  // true mientras se importan los datos
  bool _importing = false;
  late final ReminderService _reminders = widget.reminders ?? ReminderService(LocalReminderNotifier());

  // Las cifras y los accesos. Son null mientras cargan o si la API falla: cada uno se pide aparte
  // para que un fallo no tape los demás
  int? _streakWeeks;
  int? _weeklyGoal;
  int? _sessions;
  int? _friends;
  int? _requests;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    // Esperamos a que termine de construirse la pantalla antes de llamar a la API
    Future.microtask(() => auth.loadProfile());
    _loadNumbers();
  }

  @override
  void didUpdateWidget(ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reload != widget.reload) _loadNumbers();
  }

  // Pide las cifras de arriba y los datos de los accesos: racha y objetivo (GET /users/me/progress/summary),
  // entrenos (GET /users/me/progress), kcal de hoy (GET /users/me/meals) y amigos (GET /users/me/friends)
  Future<void> _loadNumbers() async {
    final auth = context.read<AuthProvider>();

    // Si falla una petición (sin conexión, respuesta rara...) esa cifra se queda en un guion
    Future<void> load<T>(Future<T> Function() request, void Function(T) apply) async {
      try {
        final result = await request();
        if (mounted) setState(() => apply(result));
      } catch (_) {}
    }

    await Future.wait([
      load(() => ProgressService.summary(auth), (s) {
        _streakWeeks = s.weeklyStreak;
        _weeklyGoal = s.weeklyGoal;
      }),
      load(() => ProgressService.progress(auth), (p) => _sessions = p.totalSessions),
      load(() => FriendService.list(auth), (f) {
        _friends = f.friends.length;
        _requests = f.requests.length;
      }),
    ]);
  }

  // Abre una pantalla y, al volver, repite las cifras: puede haber comido algo o aceptado una solicitud
  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) _loadNumbers();
  }

  // Pregunta en qué formato quiere los datos, los descarga (GET /users/me/export) y abre el menú de compartir.
  // Si falla (sin conexión...), avisa y se puede volver a intentar
  Future<void> _downloadData() async {
    final format = await showModalBottomSheet<ExportFormat>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final f in ExportFormat.values)
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: Text(f.label),
                subtitle: Text(f.description),
                onTap: () => Navigator.of(context).pop(f),
              ),
          ],
        ),
      ),
    );
    if (format == null || !mounted) return;

    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _downloading = true);

    try {
      final file = await ExportService.download(auth, format);
      await (widget.shareFile ?? shareExportFile)(file);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('No se han podido descargar tus datos: ${e.message}')));
    } catch (_) {
      // El archivo ya se ha descargado, pero el móvil no ha podido abrir el menú de compartir
      messenger.showSnackBar(const SnackBar(content: Text('Se han descargado tus datos, pero no se ha podido compartir el archivo')));
    }

    if (!mounted) return;
    setState(() => _downloading = false);
  }

  // Elige el archivo con los datos, lo manda (POST /users/me/import) y avisa de lo que se ha importado.
  // Si se cierra el selector sin elegir, no pasa nada. Si el archivo no vale o falla, avisa y se puede volver a intentar
  Future<void> _importData() async {
    final bytes = await (widget.pickImport ?? pickImportFile)();
    if (bytes == null || !mounted) return;

    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _importing = true);

    try {
      final result = await ImportService.importData(auth, bytes);
      messenger.showSnackBar(SnackBar(content: Text(result.message)));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('No se han podido importar tus datos: ${e.message}')));
    }

    if (!mounted) return;
    setState(() => _importing = false);
  }

  // Las iniciales del nombre, para cuando no hay foto
  Widget _initials(String name) {
    return Text(
      initialsOf(name),
      style: TextStyle(fontSize: 28, color: Theme.of(context).colorScheme.onPrimaryContainer, fontWeight: FontWeight.bold),
    );
  }

  // Enseña las dos opciones de la foto: elegir otra y, si tiene, quitarla
  Future<void> _photoOptions() async {
    final hasPhoto = context.read<AuthProvider>().user?.avatarUrl != null;

    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Elegir de la galería'), onTap: () => Navigator.of(context).pop('pick')),
            if (hasPhoto) ListTile(leading: const Icon(Icons.delete_outline), title: const Text('Quitar foto'), onTap: () => Navigator.of(context).pop('remove')),
          ],
        ),
      ),
    );

    if (choice == 'pick') await _changePhoto();
    if (choice == 'remove') await _removePhoto();
  }

  // Elige una foto de la galería, comprueba que vale y la sube
  Future<void> _changePhoto() async {
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);

    final picked = await (widget.pickAvatar ?? pickAvatarFromGallery)();
    if (picked == null) return;

    final problem = avatarError(picked.name, picked.bytes.length);
    if (problem != null) {
      messenger.showSnackBar(SnackBar(content: Text(problem)));
      return;
    }

    setState(() => _savingPhoto = true);
    final error = await auth.changeAvatar(bytes: picked.bytes, filename: picked.name, contentType: avatarMimeType(picked.name)!);
    if (mounted) setState(() => _savingPhoto = false);

    messenger.showSnackBar(SnackBar(content: Text(error ?? 'Foto actualizada')));
  }

  // Quita la foto y vuelven las iniciales
  Future<void> _removePhoto() async {
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _savingPhoto = true);
    final error = await auth.removeAvatar();
    if (mounted) setState(() => _savingPhoto = false);

    messenger.showSnackBar(SnackBar(content: Text(error ?? 'Foto quitada')));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;

    // Si no hay usuario (por ejemplo justo al cerrar sesión) no pintamos nada
    if (user == null) return const SizedBox();

    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 13, color: scheme.onSurfaceVariant);

    return ChromeScaffold(
      appBar: AppBar(title: const Text('Perfil')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Barra de carga mientras se piden los datos a la API
          if (auth.profileLoading || _savingPhoto) const LinearProgressIndicator(),
          // Si la API falla seguimos enseñando los datos que teníamos y avisamos del error
          if (auth.profileError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(auth.profileError!, style: TextStyle(color: Theme.of(context).colorScheme.error), textAlign: TextAlign.center),
            ),
          Row(
            children: [
              Stack(
                children: [
                  CircleAvatar(
                    radius: 40,
                  // Estos colores salen del tema, así se ven bien tanto en claro como en oscuro
                  backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                  // Con foto se ve la foto; sin ella (o si no carga) las iniciales
                    child: user.avatarUrl == null
                        ? _initials(user.name)
                        : ClipOval(
                            child: Image.network(user.avatarUrl!, width: 80, height: 80, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _initials(user.name)),
                          ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: IconButton.filled(
                      tooltip: 'Cambiar foto',
                      iconSize: 16,
                      onPressed: _savingPhoto ? null : _photoOptions,
                      icon: const Icon(Icons.photo_camera_outlined),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Sin color propio: el texto toma el color del tema (oscuro en claro y claro en oscuro)
                    Text(user.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                    // El que hay que dar para que te añadan de amigo
                    if (user.username != null) Text('@${user.username}', style: muted),
                    Text(user.email, style: muted),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ProfileStats(streakWeeks: _streakWeeks, weeklyGoal: _weeklyGoal ?? user.weeklyGoal, sessions: _sessions),
          const SizedBox(height: 12),
          ProfileShortcuts(
            friends: _friends,
            requests: _requests,
            onFriends: () => _open(const FriendsScreen()),
            onGroups: () => _open(const GroupsScreen()),
          ),
          const SizedBox(height: 8),
          // Las gráficas y el resumen viven en Progreso; aquí solo queda el acceso a la lista
          ChromeCard(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.history),
              title: const Text('Mis entrenos'),
              subtitle: const Text('Todo tu historial'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(const MySessionsScreen()),
            ),
          ),
          const SizedBox(height: 24),
          _sectionTitle('CUENTA'),
          ChromeCard(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Editar perfil'),
                  subtitle: const Text('Nombre, @usuario, email, peso, kcal y entrenos por semana'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfileEditScreen())),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: const Text('Cambiar contraseña'),
                  subtitle: const Text('La que usas para entrar'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChangePasswordScreen())),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.logout, color: scheme.error),
                  title: Text('Cerrar sesión', style: TextStyle(color: scheme.error)),
                  onTap: () => context.read<AuthProvider>().logout(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _sectionTitle('PREFERENCIAS'),
          // Avisar los días que hay rutina
          ReminderCard(service: _reminders, loadWorkouts: () => WorkoutService.myWorkouts(context.read<AuthProvider>())),
          const SizedBox(height: 8),
          // Suplementos del usuario con su hora diaria de recordatorio
          ChromeCard(
            child: ListTile(
              leading: const Icon(Icons.medication_outlined),
              title: const Text('Suplementos', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Apunta lo que tomas y su hora de recordatorio'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SupplementsScreen())),
            ),
          ),
          const SizedBox(height: 8),
          // Elegir el tema de la app: claro, oscuro o el mismo que tenga el móvil
          ChromeCard(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Tema visual', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  VisualThemePicker(
                    selected: context.watch<ThemeProvider>().visualTheme,
                    onChanged: (theme) => context.read<ThemeProvider>().setVisual(theme),
                  ),
                  const SizedBox(height: 16),
                  const Text('Modo', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  ThemeModePicker(
                    selected: context.watch<ThemeProvider>().mode,
                    onChanged: (mode) => context.read<ThemeProvider>().setMode(mode),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          // Decidir si se comparten los datos de uso (lo mismo que se pregunta al entrar)
          ChromeCard(
            child: SwitchListTile(
              title: const Text('Compartir datos de uso', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Nos ayuda a mejorar la app. No incluye tu nombre ni tus datos de salud'),
              value: context.watch<UsageProvider>().canShare,
              onChanged: (share) => context.read<UsageProvider>().setShare(share),
            ),
          ),
          const SizedBox(height: 8),
          // Volver a ver el tutorial de bienvenida en cualquier momento
          ChromeCard(
            child: ListTile(
              leading: const Icon(Icons.explore_outlined),
              title: const Text('Tutorial de bienvenida', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Repasa cómo funciona la app, tu mascota y rutinas'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (routeContext) => OnboardingScreen(onFinish: () => Navigator.of(routeContext).pop()),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          // Las conexiones: Strava manda los entrenos desde el servidor; la app de salud los envía desde el móvil
          _sectionTitle('CONEXIONES'),
          StravaCard(browser: widget.stravaBrowser),
          const SizedBox(height: 12),
          HealthCard(service: widget.healthService),
          const SizedBox(height: 12),
          // La cuenta de música (Spotify) y la playlist del entreno
          MusicCard(browser: widget.musicBrowser),
          const SizedBox(height: 20),
          _sectionTitle('TUS DATOS'),
          ChromeCard(
            child: Column(
              children: [
                // Llevarse los datos: todo en JSON o los entrenamientos en CSV
                ListTile(
                  leading: const Icon(Icons.download_outlined),
                  title: Text(_downloading ? 'Descargando…' : 'Descargar mis datos'),
                  subtitle: const Text('JSON o CSV'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _downloading ? null : _downloadData,
                ),
                const Divider(height: 1),
                // Traer de vuelta los datos: el JSON que se descargó antes
                ListTile(
                  leading: const Icon(Icons.upload_outlined),
                  title: Text(_importing ? 'Importando…' : 'Importar mis datos'),
                  subtitle: const Text('Desde un JSON descargado antes'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _importing ? null : _importData,
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          _sectionTitle('ZONA PELIGROSA'),
          // Borrar la cuenta: pide la contraseña y una confirmación más
          // La zona peligrosa lleva el borde del color del error, no el de la chapa
          ChromeCard(
            radius: 14,
            borderColor: scheme.error,
            child: ListTile(
              leading: Icon(Icons.delete_outline, color: scheme.error),
              title: Text('Borrar mi cuenta', style: TextStyle(color: scheme.error)),
              subtitle: const Text('Te pediremos la contraseña y una segunda confirmación.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DeleteAccountScreen())),
            ),
          ),
        ],
      ),
    );
  }

  // El título pequeño de una sección: CUENTA, PREFERENCIAS...
  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Semantics(
        header: true,
        child: Text(text, style: TextStyle(fontSize: 12, letterSpacing: 0.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ),
    );
  }
}
