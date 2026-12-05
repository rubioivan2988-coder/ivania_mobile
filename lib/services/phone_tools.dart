import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

class PhoneTools {
  static Future<String> getWeather(String city) async {
    final query = city.trim().isEmpty ? 'South Carolina' : city.trim();
    try {
      final uri = Uri.parse(
        'https://wttr.in/${Uri.encodeComponent(query)}?format=%l:+%C,+%t+(sensacion+%f),+humedad+%h,+viento+%w&lang=es',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200 && res.body.trim().isNotEmpty) {
        return res.body.trim();
      }
      return 'No pude consultar el clima en este momento.';
    } catch (_) {
      return 'Sin conexión para consultar el clima ahora.';
    }
  }

  static Future<String> searchWeb(String query) async {
    final q = query.trim();
    if (q.isEmpty) return 'Consulta vacía.';
    final buffer = StringBuffer();

    try {
      final wikiUri = Uri.parse(
        'https://es.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent(q)}',
      );
      final wikiRes = await http
          .get(wikiUri, headers: {'User-Agent': 'IvaniaMobile/1.0'})
          .timeout(const Duration(seconds: 7));
      if (wikiRes.statusCode == 200) {
        final data = jsonDecode(wikiRes.body) as Map<String, dynamic>;
        final extract = (data['extract'] ?? '').toString().trim();
        if (extract.isNotEmpty) {
          buffer.writeln('Wikipedia: $extract');
        }
      }
    } catch (_) {}

    try {
      final ddgUri = Uri.parse(
        'https://api.duckduckgo.com/?q=${Uri.encodeComponent(q)}&format=json&no_html=1&skip_disambig=1',
      );
      final ddgRes = await http.get(ddgUri).timeout(const Duration(seconds: 7));
      if (ddgRes.statusCode == 200) {
        final data = jsonDecode(ddgRes.body) as Map<String, dynamic>;
        final abs = (data['AbstractText'] ?? '').toString().trim();
        if (abs.isNotEmpty) {
          buffer.writeln('Resumen web: $abs');
        }
        final topics = (data['RelatedTopics'] as List<dynamic>? ?? []);
        int added = 0;
        for (final t in topics) {
          if (t is Map && t['Text'] != null && added < 3) {
            buffer.writeln('- ${t['Text']}');
            added++;
          }
        }
      }
    } catch (_) {}

    final out = buffer.toString().trim();
    return out.isNotEmpty
        ? out
        : 'No encontré resultados directos para "$q". Puedo abrir Google en el navegador si quieres.';
  }

  static Future<String> callPhone(String phone) async {
    final cleaned = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return 'Número de teléfono inválido.';
    final uri = Uri(scheme: 'tel', path: cleaned);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    return ok
        ? 'Abriendo marcador para llamar a $cleaned.'
        : 'No pude abrir el marcador para $cleaned.';
  }

  static Future<String> openWhatsApp(String phone, String message) async {
    final cleaned = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final encodedMsg = Uri.encodeComponent(message.trim());
    final url = cleaned.isNotEmpty
        ? 'https://wa.me/$cleaned?text=$encodedMsg'
        : 'https://wa.me/?text=$encodedMsg';
    final ok = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    return ok ? 'Abriendo WhatsApp.' : 'No pude abrir WhatsApp.';
  }

  static Future<String> openMaps(String place) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(place)}',
    );
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    return ok ? 'Abriendo Google Maps para "$place".' : 'No pude abrir Maps.';
  }

  static Future<String> openWeb(String urlOrQuery) async {
    final raw = urlOrQuery.trim();
    final target = raw.startsWith('http://') || raw.startsWith('https://')
        ? raw
        : 'https://www.google.com/search?q=${Uri.encodeComponent(raw)}';
    final ok = await launchUrl(
      Uri.parse(target),
      mode: LaunchMode.externalApplication,
    );
    return ok ? 'Abriendo navegador.' : 'No pude abrir el navegador.';
  }

  static Future<String> copyClipboard(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    return 'Texto copiado al portapapeles.';
  }
}
