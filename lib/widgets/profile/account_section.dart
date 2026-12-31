import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/usage_provider.dart';
import '../../screens/change_password_screen.dart';
import '../../screens/delete_account_screen.dart';
import '../../screens/onboarding_screen.dart';
import '../../screens/profile_edit_screen.dart';
import '../../services/export_service.dart';
import '../../services/http_client.dart';
import '../../services/import_service.dart';
import '../../theme/app_palette.dart';
import '../kit/kit.dart';
import '../kit/pressable.dart';

// «Tu cuenta»: editar el perfil, los datos, la contraseña y salir. Borrar la cuenta va la última y en rojo
class AccountSection extends StatefulWidget {
  const AccountSection({super.key, this.shareFile, this.pickImport});

  // Cómo se entrega el archivo con los datos. Por defecto, el menú de compartir del móvil; los tests ponen el suyo
  final FileSharer? shareFile;
  // Cómo se elige el archivo a importar. Por defecto, el selector de archivos del móvil; los tests ponen el suyo
  final ImportPicker? pickImport;

  @override
  State<AccountSection> createState() => _AccountSectionState();
}

class _AccountSectionState extends State<AccountSection> {
  // true mientras se descargan los datos
  bool _downloading = false;
  // true mientras se importan los datos
  bool _importing = false;

  void _push(WidgetBuilder builder) => Navigator.of(context).push(MaterialPageRoute(builder: builder));

  // Pregunta en qué formato quiere los datos, los descarga (GET /users/me/export) y abre el menú de compartir.
  // Si falla (sin conexión...), avisa y se puede volver a intentar
  Future<void> _downloadData() async {
    final format = await showKitSheet<ExportFormat>(
      context,
      title: 'Descargar mis datos',
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final f in ExportFormat.values)
            KitRow(
              leading: const Icon(Icons.description_outlined),
              title: f.label,
              subtitle: f.description,
              onTap: () => Navigator.of(sheetContext).pop(f),
            ),
        ],
      ),
    );
    if (format == null || !mounted) return;

    final auth = context.read<AuthProvider>();
    setState(() => _downloading = true);

    String? problem;
    try {
      final file = await ExportService.download(auth, format);
      await (widget.shareFile ?? shareExportFile)(file);
    } on ApiException catch (e) {
      problem = 'No se han podido descargar tus datos: ${e.message}';
    } catch (_) {
      // El archivo ya se ha descargado, pero el móvil no ha podido abrir el menú de compartir
      problem = 'Se han descargado tus datos, pero no se ha podido compartir el archivo';
    }

    if (!mounted) return;
    setState(() => _downloading = false);
    if (problem != null) showNotice(context, problem, icon: Icons.error_outline);
  }

  // Elige el archivo con los datos, lo manda (POST /users/me/import) y avisa de lo que se ha importado.
  // Si se cierra el selector sin elegir, no pasa nada. Si el archivo no vale o falla, avisa y se puede volver a intentar
  Future<void> _importData() async {
    final bytes = await (widget.pickImport ?? pickImportFile)();
    if (bytes == null || !mounted) return;

    final auth = context.read<AuthProvider>();
    setState(() => _importing = true);

    String message;
    var icon = Icons.check_rounded;
    try {
      message = (await ImportService.importData(auth, bytes)).message;
    } on ApiException catch (e) {
      message = 'No se han podido importar tus datos: ${e.message}';
      icon = Icons.error_outline;
    }

    if (!mounted) return;
    setState(() => _importing = false);
    showNotice(context, message, icon: icon);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    Widget row(IconData icon, String title, VoidCallback? onTap) =>
        KitRow(leading: Icon(icon), title: title, onTap: onTap);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Tu cuenta'),
        row(Icons.edit_outlined, 'Editar perfil', () => _push((_) => const ProfileEditScreen())),
        row(Icons.explore_outlined, 'Ver el tutorial',
            () => _push((route) => OnboardingScreen(onFinish: () => Navigator.of(route).pop()))),
        row(Icons.download_outlined, _downloading ? 'Descargando…' : 'Descargar mis datos', _downloading ? null : _downloadData),
        row(Icons.upload_outlined, _importing ? 'Importando…' : 'Importar mis datos', _importing ? null : _importData),
        row(Icons.lock_outline, 'Cambiar la contraseña', () => _push((_) => const ChangePasswordScreen())),
        MergeSemantics(
          child: KitRow(
            leading: const Icon(Icons.bar_chart),
            title: 'Compartir datos de uso',
            subtitle: 'Sin tu nombre ni tus datos de salud',
            trailing: Switch(
              value: context.watch<UsageProvider>().canShare,
              onChanged: (share) => context.read<UsageProvider>().setShare(share),
            ),
          ),
        ),
        row(Icons.logout, 'Cerrar sesión', () => context.read<AuthProvider>().logout()),
        Pressable(
          onTap: () => _push((_) => const DeleteAccountScreen()),
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 62),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
              child: Row(
                children: [
                  Icon(Icons.delete_outline, color: p.danger),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text('Borrar la cuenta', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.danger)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
