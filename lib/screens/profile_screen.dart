import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/friend.dart';
import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/avatar_picker.dart';
import '../services/export_service.dart';
import '../services/friend_service.dart';
import '../services/health_sync_service.dart';
import '../services/http_client.dart';
import '../services/import_service.dart';
import '../services/local_reminder_notifier.dart';
import '../services/progress_service.dart';
import '../services/reminder_service.dart';
import '../services/spotify_sign_in_service.dart';
import '../services/strava_service.dart';
import '../services/workout_service.dart';
import '../utils/avatar_image.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/health_card.dart';
import '../widgets/kit/kit.dart';
import '../widgets/music_card.dart';
import '../widgets/profile/account_section.dart';
import '../widgets/profile/add_friend_sheet.dart';
import '../widgets/profile/friends_section.dart';
import '../widgets/profile/goals_section.dart';
import '../widgets/profile/pet_card.dart';
import '../widgets/profile/profile_header.dart';
import '../widgets/reminder_card.dart';
import '../widgets/strava_card.dart';
import '../widgets/theme_mode_picker.dart';
import '../widgets/visual_theme_picker.dart';
import 'friend_profile_screen.dart';
import 'friends_screen.dart';
import 'groups_screen.dart';
import 'pet_screen.dart';

// Pantalla de perfil: quién eres, tu mascota, tus amigos, tus objetivos, el aspecto, las conexiones y la cuenta.
// Al abrirla pide los datos a la API (GET /users/me). Las piezas están en widgets/profile.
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
  // true mientras se contesta una solicitud de amistad
  bool _answering = false;
  late final ReminderService _reminders = widget.reminders ?? ReminderService(LocalReminderNotifier());

  // La mascota y los amigos se piden por separado, para que un fallo no tape lo otro
  ProgressSummary? _summary;
  bool _summaryFailed = false;
  FriendsData? _friends;
  bool _friendsFailed = false;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    // Esperamos a que termine de construirse la pantalla antes de llamar a la API
    Future.microtask(() => auth.loadProfile());
    _load();
  }

  @override
  void didUpdateWidget(ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reload != widget.reload) _load();
  }

  Future<void> _load() => Future.wait([_loadSummary(), _loadFriends()]);

  // Racha y objetivo (GET /users/me/progress/summary). Si falla se queda lo que ya había
  Future<void> _loadSummary() async {
    final auth = context.read<AuthProvider>();
    setState(() => _summaryFailed = false);
    try {
      final summary = await ProgressService.summary(auth);
      if (mounted) setState(() => _summary = summary);
    } catch (_) {
      if (mounted) setState(() => _summaryFailed = true);
    }
  }

  // Amigos y solicitudes (GET /users/me/friends)
  Future<void> _loadFriends() async {
    final auth = context.read<AuthProvider>();
    setState(() => _friendsFailed = false);
    try {
      final friends = await FriendService.list(auth);
      if (mounted) setState(() => _friends = friends);
    } catch (_) {
      if (mounted) setState(() => _friendsFailed = true);
    }
  }

  // Abre una pantalla y, al volver, lo pide todo otra vez: puede haber aceptado una solicitud
  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) _load();
  }

  Future<void> _addFriend() async {
    if (await showAddFriendSheet(context) && mounted) await _loadFriends();
  }

  // Contesta una solicitud y vuelve a pedir la lista
  Future<void> _answer(Future<void> Function() request, String fallback) async {
    setState(() => _answering = true);
    try {
      await request();
      if (mounted) await _loadFriends();
    } catch (e) {
      if (mounted) showNotice(context, e is ApiException ? e.message : fallback, icon: Icons.error_outline);
    }
    if (mounted) setState(() => _answering = false);
  }

  // Enseña las dos opciones de la foto: elegir otra y, si tiene, quitarla
  Future<void> _photoOptions() async {
    final hasPhoto = context.read<AuthProvider>().user?.avatarUrl != null;

    final choice = await showKitSheet<String>(
      context,
      title: 'Tu foto',
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          KitRow(
            leading: const Icon(Icons.photo_library_outlined),
            title: 'Elegir de la galería',
            onTap: () => Navigator.of(sheetContext).pop('pick'),
            last: !hasPhoto,
          ),
          if (hasPhoto)
            KitRow(
              leading: const Icon(Icons.delete_outline),
              title: 'Quitar foto',
              onTap: () => Navigator.of(sheetContext).pop('remove'),
              last: true,
            ),
        ],
      ),
    );

    if (choice == 'pick') await _changePhoto();
    if (choice == 'remove') await _removePhoto();
  }

  // Elige una foto de la galería, comprueba que vale y la sube
  Future<void> _changePhoto() async {
    final auth = context.read<AuthProvider>();

    final picked = await (widget.pickAvatar ?? pickAvatarFromGallery)();
    if (picked == null || !mounted) return;

    final problem = avatarError(picked.name, picked.bytes.length);
    if (problem != null) {
      showNotice(context, problem, icon: Icons.error_outline);
      return;
    }

    setState(() => _savingPhoto = true);
    final error = await auth.changeAvatar(bytes: picked.bytes, filename: picked.name, contentType: avatarMimeType(picked.name)!);
    _photoDone(error, 'Foto actualizada');
  }

  // Quita la foto y vuelven las iniciales
  Future<void> _removePhoto() async {
    final auth = context.read<AuthProvider>();

    setState(() => _savingPhoto = true);
    final error = await auth.removeAvatar();
    _photoDone(error, 'Foto quitada');
  }

  void _photoDone(String? error, String ok) {
    if (!mounted) return;
    setState(() => _savingPhoto = false);
    showNotice(context, error ?? ok, icon: error == null ? Icons.check_rounded : Icons.error_outline);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;

    // Si no hay usuario (por ejemplo justo al cerrar sesión) no pintamos nada
    if (user == null) return const SizedBox();

    final theme = context.watch<ThemeProvider>();
    final summary = _summary;

    return ChromeScaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            // Barra de carga mientras se piden los datos a la API
            if (auth.profileLoading || _savingPhoto) const LinearProgressIndicator(),
            // Si la API falla seguimos enseñando los datos que teníamos y avisamos del error
            if (auth.profileError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(auth.profileError!, style: TextStyle(color: Theme.of(context).colorScheme.error), textAlign: TextAlign.center),
              ),
            ProfileHeader(user: user, onPhoto: _savingPhoto ? null : _photoOptions),
            const SizedBox(height: 16),
            PetCard(
              summary: summary,
              userId: user.id,
              failed: _summaryFailed,
              onRetry: _loadSummary,
              onOpen: () => _open(PetScreen(summary: summary!, userId: user.id)),
            ),
            FriendsSection(
              data: _friends,
              failed: _friendsFailed,
              answering: _answering,
              onRetry: _loadFriends,
              onAdd: _addFriend,
              onAccept: (request) =>
                  _answer(() => FriendService.accept(auth, request.id), 'No se ha podido aceptar la solicitud'),
              onReject: (request) =>
                  _answer(() => FriendService.deleteRequest(auth, request.id), 'No se ha podido rechazar la solicitud'),
              onOpen: (friend) => _open(FriendProfileScreen(friend: friend)),
              onSeeAll: () => _open(const FriendsScreen()),
              onGroups: () => _open(const GroupsScreen()),
            ),
            GoalsSection(
              weeklyGoal: user.weeklyGoal ?? summary?.weeklyGoal,
              onSaved: _loadSummary,
              // Avisar los días que hay rutina
              reminder: ReminderCard(service: _reminders, loadWorkouts: () => WorkoutService.myWorkouts(context.read<AuthProvider>())),
            ),
            const SectionTitle('Aspecto'),
            ThemeModePicker(selected: theme.mode, onChanged: context.read<ThemeProvider>().setMode),
            const SizedBox(height: 10),
            VisualThemePicker(selected: theme.visualTheme, onChanged: context.read<ThemeProvider>().setVisual),
            // Strava manda los entrenos desde el servidor; la app de salud los envía desde el móvil
            const SectionTitle('Conexiones'),
            HealthCard(service: widget.healthService),
            MusicCard(browser: widget.musicBrowser),
            StravaCard(browser: widget.stravaBrowser),
            AccountSection(shareFile: widget.shareFile, pickImport: widget.pickImport),
          ],
        ),
      ),
    );
  }
}
