import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/ivania_models.dart';
import 'storage_service.dart';

class PcBridgeService {
  final StorageService storage;

  PcBridgeService(this.storage);

  String _cleanUrl(String raw) {
    var u = raw.trim();
    if (u.endsWith('/')) u = u.substring(0, u.length - 1);
    if (u.isNotEmpty && !u.startsWith('http://') && !u.startsWith('https://')) {
      u = 'http://$u';
    }
    return u;
  }

  Future<String> ping(String rawUrl, String pin) async {
    final url = _cleanUrl(rawUrl);
    if (url.isNotEmpty) {
      try {
        final h = await http
            .get(Uri.parse('$url/api/health'))
            .timeout(const Duration(seconds: 6));
        if (h.statusCode == 200) {
          return 'OK: Ivania 7.0 Clase Astra en linea ($url)';
        }
      } catch (_) {}
    }
    if (url.isEmpty || pin.trim().isEmpty) {
      return 'Ingresa la dirección de tu PC (ej. http://192.168.1.50:8765) y el PIN de 6 dígitos.';
    }
    try {
      final res = await http
          .get(
            Uri.parse('$url/ping'),
            headers: {'X-Ivania-Pin': pin.trim()},
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final host = data['host'] ?? 'PC';
        final ram = data['ram_free_gb'] ?? '--';
        return 'OK: Conectado a $host ($ram GB RAM libre)';
      }
      if (res.statusCode == 401) {
        return 'PIN incorrecto. Revisa el PIN en el panel izquierdo de Ivania 5.0 en tu PC.';
      }
      return 'Error ${res.statusCode} conectando con el PC.';
    } catch (e) {
      return 'No pude conectar con el PC. Verifica que Ivania 5.0 esté abierta y en el mismo Wi-Fi.';
    }
  }

  Future<String> checkPcScreen(String question) async {
    final url = _cleanUrl(await storage.getPcUrl());
    final pin = await storage.getPcPin();
    if (url.isEmpty || pin.isEmpty) {
      return 'Todavía no has configurado el Puente PC en Ajustes (dirección IP y PIN de Ivania 5.0).';
    }
    try {
      final res = await http
          .post(
            Uri.parse('$url/screen'),
            headers: {
              'X-Ivania-Pin': pin,
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'question': question.trim().isEmpty
                  ? 'Describe claramente qué está pasando ahora mismo en la pantalla de mi computadora.'
                  : question.trim(),
            }),
          )
          .timeout(const Duration(seconds: 45));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return (data['reply'] ?? 'Captura completada.').toString();
      }
      if (res.statusCode == 401) {
        return 'El PIN del Puente PC es incorrecto. Revísalo en Ajustes.';
      }
      return 'Tu PC devolvió error ${res.statusCode} al capturar la pantalla.';
    } catch (_) {
      return 'No pude comunicarme con tu PC. Revisa que Ivania 5.0 esté abierta en tu computadora.';
    }
  }

  Future<String> runOnPc(String command) async {
    final url = _cleanUrl(await storage.getPcUrl());
    final pin = await storage.getPcPin();
    if (url.isEmpty || pin.isEmpty) {
      return 'Primero configura la dirección y el PIN de tu PC en Ajustes.';
    }
    try {
      final res = await http
          .post(
            Uri.parse('$url/command'),
            headers: {
              'X-Ivania-Pin': pin,
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'command': command}),
          )
          .timeout(const Duration(seconds: 45));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return (data['reply'] ?? 'Orden ejecutada en tu PC.').toString();
      }
      if (res.statusCode == 401) {
        return 'El PIN del Puente PC es incorrecto.';
      }
      return 'Error ${res.statusCode} ejecutando la orden en tu PC.';
    } catch (_) {
      return 'No pude alcanzar tu PC. Verifica que Ivania 5.0 esté abierta.';
    }
  }

  Future<Map<String, dynamic>?> syncWithPc({
    required List<MemoryFact> memories,
    required List<TaskItem> tasks,
  }) async {
    final url = _cleanUrl(await storage.getPcUrl());
    final pin = await storage.getPcPin();
    if (url.isEmpty || pin.isEmpty) return null;
    try {
      final res = await http
          .post(
            Uri.parse('$url/sync'),
            headers: {
              'X-Ivania-Pin': pin,
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'memories': memories.map((m) => m.text).toList(),
              'tasks': tasks
                  .map((t) => {'titulo': t.title, 'hecho': t.done})
                  .toList(),
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }
}
