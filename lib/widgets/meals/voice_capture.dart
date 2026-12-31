import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../providers/auth_provider.dart';
import '../../services/http_client.dart';
import '../../services/meal_service.dart';
import 'estimate_draft.dart';

// Los estados de la grabación: parado, grabando y subiendo el archivo
enum VoiceState { idle, recording, sending }

// La grabación por voz y lo que la API entiende de ella
class VoiceCapture extends ChangeNotifier {
  VoiceState state = VoiceState.idle;
  String? error;
  EstimateDraft? draft;

  AudioRecorder? _recorder;
  String? _path;
  bool _disposed = false;

  void _update() {
    if (!_disposed) notifyListeners();
  }

  void _clear() {
    draft?.dispose();
    draft = null;
    error = null;
    state = VoiceState.idle;
  }

  void discard() {
    _clear();
    _update();
  }

  Future<void> start() async {
    // Si había una estimación anterior, esta grabación la sustituye
    discard();
    final recorder = AudioRecorder();
    String? path;

    try {
      // La primera vez abre el diálogo de permiso del micrófono
      final granted = await recorder.hasPermission();
      if (!granted) {
        await recorder.dispose();
        error = 'No has dado permiso para usar el micrófono. Puedes escribir lo que has comido y estimarlo con IA.';
        _update();
        return;
      }

      // El audio se guarda en la carpeta temporal del móvil, como .m4a (AAC)
      final dir = await getTemporaryDirectory();
      path = '${dir.path}/spotter-audio-${DateTime.now().millisecondsSinceEpoch}.m4a';
      await recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 128000, sampleRate: 44100, numChannels: 1), path: path);
    } catch (_) {
      await recorder.dispose();
      error = 'No se ha podido empezar a grabar';
      _update();
      return;
    }

    if (_disposed) {
      await recorder.dispose();
      return;
    }
    _recorder = recorder;
    _path = path;
    state = VoiceState.recording;
    _update();
  }

  // Para la grabación y sube el audio. Si falla, se queda el mensaje y se puede reintentar
  Future<void> stop(AuthProvider auth) async {
    final recorder = _recorder;
    if (recorder == null) return;
    _recorder = null;
    state = VoiceState.sending;
    _update();

    String? path;
    try {
      path = await recorder.stop() ?? _path;
    } catch (_) {
      // Si parar falla, el archivo a medias no vale: se borra
      await _delete(_path);
    }
    await recorder.dispose();

    if (path == null) {
      error = 'No se ha podido terminar de grabar';
      state = VoiceState.idle;
      _update();
      return;
    }

    try {
      final estimate = await MealService.estimateMealAudio(auth, File(path));
      if (_disposed) return;
      draft = EstimateDraft(
        title: 'Estimación por audio (aproximada)',
        understood: estimate.transcription.isEmpty ? '' : 'He entendido: «${estimate.transcription}»',
        items: estimate.items,
      );
    } catch (e) {
      error = e is ApiException ? e.message : 'No se ha podido subir el audio';
    } finally {
      state = VoiceState.idle;
      _update();
      // El archivo temporal ya no hace falta, se suba o no
      await _delete(path);
    }
  }

  // Cancela la grabación: el audio se descarta, no se sube ni se guarda
  Future<void> cancel() async {
    final recorder = _recorder;
    if (recorder == null) return;
    _recorder = null;

    try {
      await recorder.cancel();
    } catch (_) {
      await _delete(_path);
    }
    await recorder.dispose();
    state = VoiceState.idle;
    _update();
  }

  Future<void> _delete(String? path) async {
    if (path == null) return;
    try {
      await File(path).delete();
    } catch (_) {}
  }

  @override
  void dispose() {
    _disposed = true;
    draft?.dispose();
    // Si se sale con una grabación en curso, se para (y se suelta el micrófono)
    _recorder?.dispose();
    super.dispose();
  }
}
