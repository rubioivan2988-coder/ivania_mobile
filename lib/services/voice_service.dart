import 'dart:convert';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart';

class VoiceService {
  static const String _magpieBase =
      'https://877104f7-e885-42b9-8de8-f6e4c6303969.invocation.api.nvcf.nvidia.com/v1/audio';

  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();
  final AudioPlayer _player = AudioPlayer();

  bool _sttReady = false;
  bool isSpeaking = false;
  bool useNvidiaVoice = true;
  String _apiKey = '';
  Map<String, String>? _magpieVoices;

  Future<void> init({
    double speechRate = 0.52,
    bool nvidiaVoice = true,
    String apiKey = '',
  }) async {
    useNvidiaVoice = nvidiaVoice;
    _apiKey = apiKey.trim();
    await _tts.setLanguage('es-US');
    await _tts.setSpeechRate(speechRate);
    await _tts.setPitch(1.04);
    _tts.setStartHandler(() => isSpeaking = true);
    _tts.setCompletionHandler(() => isSpeaking = false);
    _tts.setCancelHandler(() => isSpeaking = false);
    _tts.setErrorHandler((_) => isSpeaking = false);
    _player.onPlayerComplete.listen((_) => isSpeaking = false);
  }

  void updateConfig({required bool nvidiaVoice, required String apiKey}) {
    useNvidiaVoice = nvidiaVoice;
    _apiKey = apiKey.trim();
  }

  Future<void> setSpeechRate(double rate) async {
    await _tts.setSpeechRate(rate);
  }

  bool _looksEnglish(String text) {
    final low = ' ${text.toLowerCase()} ';
    int enHits = 0;
    for (final w in [' the ', ' and ', ' with ', ' your ', ' is ', ' are ', ' this ']) {
      if (low.contains(w)) enHits++;
    }
    int esHits = 0;
    for (final w in [' el ', ' la ', ' los ', ' las ', ' que ', ' con ', ' para ', ' tu ', ' esta ']) {
      if (low.contains(w)) esHits++;
    }
    return enHits > esHits && enHits >= 2;
  }

  Future<Map<String, String>> _discoverMagpieVoices() async {
    if (_magpieVoices != null) return _magpieVoices!;
    final voices = {
      'es': 'Magpie-Multilingual.ES-US.Sofia',
      'en': 'Magpie-Multilingual.EN-US.Aria',
    };
    try {
      final res = await http.get(
        Uri.parse('$_magpieBase/list_voices'),
        headers: {'Authorization': 'Bearer $_apiKey'},
      ).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final flat = <String>[];
        if (decoded is Map) {
          for (final v in decoded.values) {
            if (v is List) {
              for (final item in v) {
                if (item is String) flat.add(item);
                if (item is Map && item['name'] != null) flat.add(item['name'].toString());
              }
            } else if (v is Map && v['voices'] is List) {
              for (final item in (v['voices'] as List)) {
                flat.add(item.toString());
              }
            }
          }
        } else if (decoded is List) {
          for (final item in decoded) {
            flat.add(item.toString());
          }
        }
        final es = flat.where((v) => v.toLowerCase().contains('es-us')).toList();
        final en = flat.where((v) => v.toLowerCase().contains('en-us')).toList();
        if (es.isNotEmpty) voices['es'] = es.first;
        if (en.isNotEmpty) voices['en'] = en.first;
      }
    } catch (_) {}
    _magpieVoices = voices;
    return voices;
  }

  Uint8List _wrapPcmAsWav(Uint8List pcm, {int sampleRate = 22050}) {
    if (pcm.length >= 4 &&
        pcm[0] == 0x52 &&
        pcm[1] == 0x49 &&
        pcm[2] == 0x46 &&
        pcm[3] == 0x46) {
      return pcm;
    }
    final byteRate = sampleRate * 2;
    final dataSize = pcm.length;
    final fileSize = 36 + dataSize;
    final header = ByteData(44);
    header.setUint32(0, 0x52494646, Endian.big); // RIFF
    header.setUint32(4, fileSize, Endian.little);
    header.setUint32(8, 0x57415645, Endian.big); // WAVE
    header.setUint32(12, 0x666d7420, Endian.big); // fmt
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little); // PCM
    header.setUint16(22, 1, Endian.little); // mono
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, byteRate, Endian.little);
    header.setUint16(32, 2, Endian.little);
    header.setUint16(34, 16, Endian.little);
    header.setUint32(36, 0x64617461, Endian.big); // data
    header.setUint32(40, dataSize, Endian.little);

    final out = Uint8List(44 + dataSize);
    out.setRange(0, 44, header.buffer.asUint8List());
    out.setRange(44, 44 + dataSize, pcm);
    return out;
  }

  Future<bool> _tryNvidiaMagpie(String clean, bool isEn) async {
    if (!useNvidiaVoice || _apiKey.isEmpty) return false;
    try {
      final voices = await _discoverMagpieVoices();
      final req = http.MultipartRequest('POST', Uri.parse('$_magpieBase/synthesize'));
      req.headers['Authorization'] = 'Bearer $_apiKey';
      req.fields['text'] = clean.length > 700 ? clean.substring(0, 700) : clean;
      req.fields['language'] = isEn ? 'en-US' : 'es-US';
      req.fields['voice'] = isEn ? voices['en']! : voices['es']!;
      req.fields['encoding'] = 'LINEAR_PCM';

      final streamed = await req.send().timeout(const Duration(seconds: 9));
      if (streamed.statusCode != 200) return false;
      final bytes = await streamed.stream.toBytes();
      if (bytes.length < 512) return false;

      final wav = _wrapPcmAsWav(bytes);
      isSpeaking = true;
      await _player.play(BytesSource(wav));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> speak(String text) async {
    final clean = text
        .replaceAll(RegExp(r'[*#`_~]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (clean.isEmpty) return;

    await stopSpeaking();
    final isEn = _looksEnglish(clean);

    final magpieOk = await _tryNvidiaMagpie(clean, isEn);
    if (magpieOk) return;

    await _tts.setLanguage(isEn ? 'en-US' : 'es-US');
    isSpeaking = true;
    await _tts.speak(clean);
  }

  Future<void> stopSpeaking() async {
    isSpeaking = false;
    try {
      await _player.stop();
    } catch (_) {}
    try {
      await _tts.stop();
    } catch (_) {}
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

  void dispose() {
    _player.dispose();
  }
}
