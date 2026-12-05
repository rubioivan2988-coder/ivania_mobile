import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/ivania_models.dart';
import 'phone_tools.dart';
import 'storage_service.dart';

class BrainReply {
  final String text;
  final List<String> actionsExecuted;

  BrainReply({required this.text, this.actionsExecuted = const []});
}

class IvaniaBrain {
  static const String _endpoint =
      'https://integrate.api.nvidia.com/v1/chat/completions';

  final StorageService storage;

  IvaniaBrain(this.storage);

  List<Map<String, dynamic>> get _toolsSchema => [
        {
          'type': 'function',
          'function': {
            'name': 'guardar_memoria',
            'description':
                'Guarda un dato importante permanente sobre Ivan, su familia, preferencias o proyectos.',
            'parameters': {
              'type': 'object',
              'properties': {
                'dato': {'type': 'string', 'description': 'Hecho a recordar'}
              },
              'required': ['dato'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'agregar_pendiente',
            'description': 'Agrega una tarea o pendiente a la lista de Ivan.',
            'parameters': {
              'type': 'object',
              'properties': {
                'titulo': {'type': 'string', 'description': 'DescripciÃ³n de la tarea'}
              },
              'required': ['titulo'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'completar_pendiente',
            'description': 'Marca como completada una tarea pendiente que coincida con el texto.',
            'parameters': {
              'type': 'object',
              'properties': {
                'texto': {'type': 'string', 'description': 'Palabra clave o tÃ­tulo de la tarea'}
              },
              'required': ['texto'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'consultar_clima',
            'description': 'Consulta el clima actual en una ciudad o regiÃ³n.',
            'parameters': {
              'type': 'object',
              'properties': {
                'ciudad': {'type': 'string', 'description': 'Ciudad o estado'}
              },
              'required': ['ciudad'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'buscar_internet',
            'description': 'Busca informaciÃ³n en internet y Wikipedia en tiempo real.',
            'parameters': {
              'type': 'object',
              'properties': {
                'consulta': {'type': 'string', 'description': 'QuÃ© buscar'}
              },
              'required': ['consulta'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'llamar_telefono',
            'description': 'Abre el marcador del telÃ©fono para llamar a un nÃºmero.',
            'parameters': {
              'type': 'object',
              'properties': {
                'numero': {'type': 'string', 'description': 'NÃºmero de telÃ©fono'}
              },
              'required': ['numero'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'abrir_whatsapp',
            'description': 'Abre WhatsApp con un mensaje listo para enviar.',
            'parameters': {
              'type': 'object',
              'properties': {
                'numero': {'type': 'string', 'description': 'NÃºmero opcional con cÃ³digo de paÃ­s'},
                'mensaje': {'type': 'string', 'description': 'Texto del mensaje'}
              },
              'required': ['mensaje'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'abrir_mapa',
            'description': 'Abre Google Maps buscando un lugar o direcciÃ³n.',
            'parameters': {
              'type': 'object',
              'properties': {
                'lugar': {'type': 'string', 'description': 'DirecciÃ³n o lugar'}
              },
              'required': ['lugar'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'abrir_web',
            'description': 'Abre una pÃ¡gina web o una bÃºsqueda en el navegador del telÃ©fono.',
            'parameters': {
              'type': 'object',
              'properties': {
                'destino': {'type': 'string', 'description': 'URL o bÃºsqueda'}
              },
              'required': ['destino'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'copiar_portapapeles',
            'description': 'Copia un borrador o texto Ãºtil al portapapeles del telÃ©fono.',
            'parameters': {
              'type': 'object',
              'properties': {
                'texto': {'type': 'string', 'description': 'Texto a copiar'}
              },
              'required': ['texto'],
            },
          },
        },
      ];

  Future<String> testApiKey(String apiKey, String model) async {
    if (apiKey.trim().isEmpty) return 'Falta la clave NVIDIA (nvapi-...).';
    try {
      final res = await http
          .post(
            Uri.parse(_endpoint),
            headers: {
              'Authorization': 'Bearer ${apiKey.trim()}',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'model': model,
              'messages': [
                {'role': 'user', 'content': 'Di solo: Conectada.'}
              ],
              'max_tokens': 24,
            }),
          )
          .timeout(const Duration(seconds: 20));
      if (res.statusCode == 200) {
        return 'OK';
      }
      return 'Error ${res.statusCode}: revisa tu clave NVIDIA o el modelo.';
    } catch (e) {
      return 'Error de conexiÃ³n: $e';
    }
  }

  Future<BrainReply> ask({
    required String userText,
    required List<ChatMessage> history,
    required List<MemoryFact> memories,
    required List<TaskItem> tasks,
    required Future<void> Function(String fact) onAddMemory,
    required Future<void> Function(String title) onAddTask,
    required Future<bool> Function(String query) onCompleteTask,
  }) async {
    final apiKey = await storage.getApiKey();
    if (apiKey.isEmpty) {
      return BrainReply(
        text:
            'TodavÃ­a no tengo tu clave de NVIDIA conectada. Toca el Ã­cono de Ajustes arriba a la derecha, pega tu clave nvapi-... y dale a Guardar.',
      );
    }

    final model = await storage.getModel();
    final now = DateTime.now();
    final memText = memories.isEmpty
        ? 'Ninguno todavÃ­a.'
        : memories.map((m) => '- ${m.text}').join('\n');
    final openTasks = tasks.where((t) => !t.done).toList();
    final taskText = openTasks.isEmpty
        ? 'Sin pendientes abiertos.'
        : openTasks.map((t) => '- ${t.title}').join('\n');

    final systemPrompt = '''
Eres Ivania, la asistente personal inteligente de voz de Ivan en su telÃ©fono Android (OnePlus).
Fecha y hora local actual: ${now.toLocal().toString().substring(0, 16)}.

Personalidad:
- Habla siempre en espaÃ±ol natural, directo, cercano y claro (estilo Jarvis: resolutiva, leal, cero rodeos).
- Tus respuestas se leen en voz alta, asÃ­ que sÃ© concisa (2 a 4 frases claras salvo que Ivan pida una explicaciÃ³n larga) y evita sÃ­mbolos raros de Markdown.
- Usa tus herramientas reales cuando Ivan te pida recordar algo, anotar/completar pendientes, ver el clima, buscar en internet, llamar, mandar WhatsApp, abrir Maps, abrir una web o copiar un texto.

Memoria permanente de Ivan:
$memText

Pendientes abiertos de Ivan:
$taskText
''';

    final messages = <Map<String, dynamic>>[
      {'role': 'system', 'content': systemPrompt},
    ];

    final recent = history.length > 12 ? history.sublist(history.length - 12) : history;
    for (final m in recent) {
      if (m.role == 'user' || m.role == 'assistant') {
        messages.add({'role': m.role, 'content': m.text});
      }
    }
    messages.add({'role': 'user', 'content': userText});

    final executed = <String>[];

    try {
      final useTools = !model.contains('deepseek-r1');

      final firstRes = await http
          .post(
            Uri.parse(_endpoint),
            headers: {
              'Authorization': 'Bearer $apiKey',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'model': model,
              'messages': messages,
              'temperature': 0.5,
              'max_tokens': 1024,
              if (useTools) 'tools': _toolsSchema,
              if (useTools) 'tool_choice': 'auto',
            }),
          )
          .timeout(const Duration(seconds: 35));

      if (firstRes.statusCode != 200) {
        return BrainReply(
          text:
              'NVIDIA devolviÃ³ cÃ³digo ${firstRes.statusCode}. Puede haber cola en el servidor gratis; intÃ©ntalo de nuevo en unos segundos.',
        );
      }

      final data = jsonDecode(firstRes.body) as Map<String, dynamic>;
      final choice = (data['choices'] as List<dynamic>).first as Map<String, dynamic>;
      final msg = choice['message'] as Map<String, dynamic>;
      final toolCalls = msg['tool_calls'] as List<dynamic>?;

      if (toolCalls != null && toolCalls.isNotEmpty) {
        messages.add(msg);

        for (final call in toolCalls) {
          final fn = (call as Map<String, dynamic>)['function'] as Map<String, dynamic>;
          final name = (fn['name'] ?? '').toString();
          final rawArgs = (fn['arguments'] ?? '{}').toString();
          Map<String, dynamic> args = {};
          try {
            args = jsonDecode(rawArgs) as Map<String, dynamic>;
          } catch (_) {}

          String result = 'AcciÃ³n ejecutada.';
          switch (name) {
            case 'guardar_memoria':
              final dato = (args['dato'] ?? '').toString().trim();
              if (dato.isNotEmpty) {
                await onAddMemory(dato);
                executed.add('Memoria guardada');
                result = 'Guardado en memoria permanente: $dato';
              }
              break;
            case 'agregar_pendiente':
              final titulo = (args['titulo'] ?? '').toString().trim();
              if (titulo.isNotEmpty) {
                await onAddTask(titulo);
                executed.add('Pendiente agregado');
                result = 'Pendiente anotado: $titulo';
              }
              break;
            case 'completar_pendiente':
              final texto = (args['texto'] ?? '').toString().trim();
              final ok = await onCompleteTask(texto);
              executed.add(ok ? 'Pendiente completado' : 'Pendiente no encontrado');
              result = ok
                  ? 'Tarea marcada como completada.'
                  : 'No encontrÃ© una tarea abierta que coincida con "$texto".';
              break;
            case 'consultar_clima':
              final ciudad = (args['ciudad'] ?? 'South Carolina').toString();
              result = await PhoneTools.getWeather(ciudad);
              executed.add('Clima consultado');
              break;
            case 'buscar_internet':
              final consulta = (args['consulta'] ?? '').toString();
              result = await PhoneTools.searchWeb(consulta);
              executed.add('BÃºsqueda web');
              break;
            case 'llamar_telefono':
              final numero = (args['numero'] ?? '').toString();
              result = await PhoneTools.callPhone(numero);
              executed.add('Llamada iniciada');
              break;
            case 'abrir_whatsapp':
              final numero = (args['numero'] ?? '').toString();
              final texto = (args['mensaje'] ?? '').toString();
              result = await PhoneTools.openWhatsApp(numero, texto);
              executed.add('WhatsApp abierto');
              break;
            case 'abrir_mapa':
              final lugar = (args['lugar'] ?? '').toString();
              result = await PhoneTools.openMaps(lugar);
              executed.add('Maps abierto');
              break;
            case 'abrir_web':
              final destino = (args['destino'] ?? '').toString();
              result = await PhoneTools.openWeb(destino);
              executed.add('Navegador abierto');
              break;
            case 'copiar_portapapeles':
              final texto = (args['texto'] ?? '').toString();
              result = await PhoneTools.copyClipboard(texto);
              executed.add('Copiado al portapapeles');
              break;
          }

          messages.add({
            'role': 'tool',
            'tool_call_id': call['id'],
            'content': result,
          });
        }

        final secondRes = await http
            .post(
              Uri.parse(_endpoint),
              headers: {
                'Authorization': 'Bearer $apiKey',
                'Content-Type': 'application/json',
              },
              body: jsonEncode({
                'model': model,
                'messages': messages,
                'temperature': 0.5,
                'max_tokens': 800,
              }),
            )
            .timeout(const Duration(seconds: 30));

        if (secondRes.statusCode == 200) {
          final secondData = jsonDecode(secondRes.body) as Map<String, dynamic>;
          final secondChoice =
              (secondData['choices'] as List<dynamic>).first as Map<String, dynamic>;
          final content = _cleanThinkTags(
            ((secondChoice['message'] as Map<String, dynamic>)['content'] ?? '')
                .toString(),
          );
          return BrainReply(
            text: content.isNotEmpty ? content : 'Listo, Ivan. AcciÃ³n completada.',
            actionsExecuted: executed,
          );
        }
      }

      final content = _cleanThinkTags((msg['content'] ?? '').toString());
      return BrainReply(
        text: content.isNotEmpty
            ? content
            : 'Te escuchÃ©, Ivan, pero el servidor no devolviÃ³ texto. Intenta otra vez.',
        actionsExecuted: executed,
      );
    } catch (e) {
      return BrainReply(
        text: 'Hubo un problema de conexiÃ³n con NVIDIA. Revisa tu seÃ±al e intenta de nuevo.',
        actionsExecuted: executed,
      );
    }
  }

  String _cleanThinkTags(String input) {
    return input
        .replaceAll(RegExp(r'<think>[\s\S]*?</think>', multiLine: true), '')
        .trim();
  }
}

