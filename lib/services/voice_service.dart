import 'package:flutter_tts/flutter_tts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart';

class VoiceService {
  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _sttReady = false;
  bool isSpeaking = false;

  Future<void> init({double speechRate = 0.52}) async {
    await _tts.setLanguage('es-US');
    await _tts.setSpeechRate(speechRate);
    await _tts.setPitch(1.04);
    _tts.setStartHandler(() => isSpeaking = true);
    _tts.setCompletionHandler(() => isSpeaking = false);
    _tts.setCancelHandler(() => isSpeaking = false);
    _tts.setErrorHandler((_) => isSpeaking = false);
  }

  Future<void> setSpeechRate(double rate) async {
    await _tts.setSpeechRate(rate);
  }

  Future<void> speak(String text) async {
    final clean = text
        .replaceAll(RegExp(r'[*#`_]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (clean.isEmpty) return;
    await _tts.stop();
    isSpeaking = true;
    await _tts.speak(clean);
  }

  Future<void> stopSpeaking() async {
    isSpeaking = false;
    await _tts.stop();
  }

  Future<bool> startListening({
    required void Function(String partialOrFinal, bool isFinal) onResult,
    required void Function(String status) onStatus,
  }) async {
    final mic = await Permission.microphone.request();
    if (!mic.isGranted) {
      onStatus('Permiso de micrófono denegado');
      return false;
    }

    await stopSpeaking();

    if (!_sttReady) {
      _sttReady = await _stt.initialize(
        onStatus: onStatus,
        onError: (err) => onStatus('Error voz: ${err.errorMsg}'),
      );
    }
    if (!_sttReady) {
      onStatus('Micrófono no disponible en este dispositivo');
      return false;
    }

    await _stt.listen(
      localeId: 'es_US',
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 3),
      onResult: (res) {
        onResult(res.recognizedWords, res.finalResult);
      },
    );
    return true;
  }

  Future<void> stopListening() async {
    if (_stt.isListening) {
      await _stt.stop();
    }
  }
}
