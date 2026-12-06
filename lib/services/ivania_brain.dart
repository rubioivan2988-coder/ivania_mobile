import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../models/ivania_models.dart';
import 'pc_bridge_service.dart';
import 'phone_tools.dart';
import 'storage_service.dart';

class BrainReply {
  final String text;
  final List<String> actionsExecuted;
  final bool ironManActivated;

  BrainReply({
    required this.text,
    this.actionsExecuted = const [],
    this.ironManActivated = false,
  });
}

class IvaniaBrain {
  static const String _endpoint =
      'https://integrate.api.nvidia.com/v1/chat/completions';

  static const List<String> _visionModels = [
    StorageService.modelTitan,
    StorageService.modelVisionVl,
    StorageService.modelKimi,
  ];

  final StorageService storage;
  late final PcBridgeService pcBridge;

  IvaniaBrain(this.storage) {
    pcBridge = PcBridgeService(storage);
  }

  List<Map<String, dynamic>> get _toolsSchema => [
        {
          'type': 'function',
          'function': {
            'name': 'ver_pantalla_pc',
            'description':
                'Captura y analiza en vivo la pantalla de la computadora de escritorio de Ivan a través del Puente PC.',
            'parameters': {
              'type': 'object',
              'properties': {
                'pregunta': {
                  'type': 'string',
                  'description': 'Qué revisar en la pantalla de la computadora'
                }
              },
              'required': ['pregunta'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'ejecutar_en_pc',
            'description':
                'Envía una orden directa a Ivania 5.0 en la computadora de Ivan (abrir programas, limpiar RAM, activar Iron Man en PC, buscar en Biblioteca RAG o ejecutar Blender).',
            'parameters': {
              'type': 'object',
              'properties': {
                'comando': {
                  'type': 'string',
                  'description': 'Orden exacta a ejecutar en la computadora'
                }
              },
              'required': ['comando'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'protocolo_iron_man',
            'description':
                'Activa el Protocolo Iron Man dorado en la interfaz del teléfono con saludo estilo Jarvis.',
            'parameters': {
              'type': 'object',
              'properties': {
                'invitado': {
                  'type': 'string',
                  'description': 'Nombre opcional de un amigo o compañero presente'
                }
              },
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'guardar_memoria',
            'description':
                'Guarda un dato importante permanente sobre Ivan, sus proyectos o preferencias.',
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
                'titulo': {'type': 'string', 'description': 'Descripción de la tarea'}
              },
              'required': ['titulo'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'completar_pendiente',
            'description':
                'Marca como completada una tarea pendiente que coincida con el texto.',
            'parameters': {
              'type': 'object',
              'properties': {
                'texto': {
                  'type': 'string',
                  'description': 'Palabra clave o título de la tarea'
                }
              },
              'required': ['texto'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'consultar_clima',
            'description': 'Consulta el clima actual en una ciudad o región.',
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
            'description': 'Busca información en internet y Wikipedia en tiempo real.',
            'parameters': {
              'type': 'object',
              'properties': {
                'consulta': {'type': 'string', 'description': 'Qué buscar'}
              },
              'required': ['consulta'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'llamar_telefono',
            'description': 'Abre el marcador del teléfono para llamar a un número.',
            'parameters': {
              'type': 'object',
              'properties': {
                'numero': {'type': 'string', 'description': 'Número de teléfono'}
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
                'numero': {
                  'type': 'string',
                  'description': 'Número opcional con código de país'
                },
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
            'description': 'Abre Google Maps buscando un lugar o dirección.',
            'parameters': {
              'type': 'object',
              'properties': {
                'lugar': {'type': 'string', 'description': 'Dirección o lugar'}
              },
              'required': ['lugar'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'abrir_web',
            'description':
                'Abre una página web o una búsqueda en el navegador del teléfono.',
            'parameters': {
              'type': 'object',
              'properties': {
                'destino': {'type': 'string', 'description': 'URL o búsqueda'}
              },
              'required': ['destino'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'copiar_portapapeles',
            'description':
                'Copia un borrador, traducción o texto útil al portapapeles del teléfono.',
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
          .timeout(const Duration(seconds: 22));
      if (res.statusCode == 200) {
        return 'OK';
      }
      return 'Error ${res.statusCode}: revisa tu clave NVIDIA o prueba otro modelo.';
    } catch (e) {
      return 'Error de conexión: $e';
    }
  }

  Future<BrainReply> analyzeImage({
    required Uint8List imageBytes,
    required String prompt,
  }) async {
    final apiKey = await storage.getApiKey();
    if (apiKey.isEmpty) {
      return BrainReply(
        text:
            'Falta tu clave NVIDIA en Ajustes para analizar fotos con la cámara.',
      );
    }

    final b64 = base64Encode(imageBytes);
    final effectivePrompt = prompt.trim().isEmpty
        ? 'Describe claramente lo que ves en esta imagen en español. Si contiene una lista, factura, etiqueta o texto, extráelo ordenado y limpio.'
        : 'Responde en español claro y directo. $prompt';

    for (final model in _visionModels) {
      try {
        final res = await http
            .post(
              Uri.parse(_endpoint),
              headers: {
                'Authorization': 'Bearer $apiKey',
                'Content-Type': 'application/json',
              },
              body: jsonEncode({
                'model': model,
                'messages': [
                  {
                    'role': 'user',
                    'content': [
                      {'type': 'text', 'text': effectivePrompt},
                      {
                        'type': 'image_url',
                        'image_url': {'url': 'data:image/jpeg;base64,$b64'},
                      },
                    ],
                  }
                ],
                'max_tokens': 1400,
                'temperature': 0.25,
              }),
            )
            .timeout(const Duration(seconds: 45));

        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final choice =
              (data['choices'] as List<dynamic>).first as Map<String, dynamic>;
          final msg = choice['message'] as Map<String, dynamic>;
          final txt = _cleanThinkTags((msg['content'] ?? '').toString());
          if (txt.isNotEmpty) {
            return BrainReply(
              text: txt,
              actionsExecuted: ['Visión IA (${model.split('/').last})'],
            );
          }
        }
      } catch (_) {
        continue;
      }
    }

    return BrainReply(
      text:
          'Los servidores de visión de NVIDIA están ocupados en este instante. Inténtalo de nuevo en unos segundos.',
    );
  }

  List<String> _fallbackCascade(String primary) {
    final list = <String>[primary];
    for (final m in [
      StorageService.modelAgil,
      StorageService.modelRayo,
      StorageService.modelKimi,
    ]) {
      if (!list.contains(m)) list.add(m);
    }
    return list;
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
    final low = userText.toLowerCase();
    if (low.contains('protocolo iron man') ||
        low.contains('modo iron man') ||
        low.contains('modo armadura')) {
      return BrainReply(
        text:
            'Protocolo Iron Man activado, señor. Ivania Mobile 2 punto 0 con cuatro cerebros NVIDIA y visión en línea. A sus órdenes.',
        actionsExecuted: ['Protocolo Iron Man'],
        ironManActivated: true,
      );
    }

    final apiKey = await storage.getApiKey();
    if (apiKey.isEmpty) {
      return BrainReply(
        text:
            'Todavía no tengo tu clave de NVIDIA conectada. Toca el ícono de Ajustes arriba a la derecha, pega tu clave nvapi-... y dale a Guardar.',
      );
    }

    final primaryModel = await storage.getModel();
    final now = DateTime.now();
    final memText = memories.isEmpty
        ? 'Ninguno todavía.'
        : memories.map((m) => '- ${m.text}').join('\n');
    final openTasks = tasks.where((t) => !t.done).toList();
    final taskText = openTasks.isEmpty
        ? 'Sin pendientes abiertos.'
        : openTasks.map((t) => '- ${t.title}').join('\n');

    final systemPrompt = '''
Eres Ivania 2.0 (NVIDIA Ultimate Mobile), la asistente personal inteligente de voz de Ivan en su teléfono Android (OnePlus).
Fecha y hora local actual: ${now.toLocal().toString().substring(0, 16)}.

Personalidad:
- Habla en español natural, directo, cercano y claro (o en inglés si Ivan te habla en inglés o te pide redactar un mensaje/cotización en inglés).
- Tus respuestas se leen en voz alta, así que sé concisa (2 a 4 frases claras salvo que Ivan pida un análisis profundo) y evita símbolos raros de Markdown.
- Si Ivan pide revisar la pantalla de su computadora o ejecutar algo en su PC, USA SIEMPRE ver_pantalla_pc o ejecutar_en_pc.
- Usa tus herramientas reales cuando Ivan pida recordar algo, anotar/completar pendientes, ver el clima, buscar en internet, llamar, mandar WhatsApp, abrir Maps, abrir una web, activar Protocolo Iron Man o copiar un texto.

Memoria permanente de Ivan:
$memText

Pendientes abiertos de Ivan:
$taskText
''';

    final baseMessages = <Map<String, dynamic>>[
      {'role': 'system', 'content': systemPrompt},
    ];

    final recent =
        history.length > 12 ? history.sublist(history.length - 12) : history;
    for (final m in recent) {
      if (m.role == 'user' || m.role == 'assistant') {
        baseMessages.add({'role': m.role, 'content': m.text});
      }
    }
    baseMessages.add({'role': 'user', 'content': userText});

    final executed = <String>[];
    bool ironManHit = false;

    for (final model in _fallbackCascade(primaryModel)) {
      try {
        final messages = List<Map<String, dynamic>>.from(baseMessages);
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
                'max_tokens': 1200,
                'tools': _toolsSchema,
                'tool_choice': 'auto',
              }),
            )
            .timeout(const Duration(seconds: 40));

        if (firstRes.statusCode != 200) {
          continue;
        }

        final data = jsonDecode(firstRes.body) as Map<String, dynamic>;
        final choice =
            (data['choices'] as List<dynamic>).first as Map<String, dynamic>;
        final msg = choice['message'] as Map<String, dynamic>;
        final toolCalls = msg['tool_calls'] as List<dynamic>?;

        if (toolCalls != null && toolCalls.isNotEmpty) {
          messages.add(msg);

          for (final call in toolCalls) {
            final fn =
                (call as Map<String, dynamic>)['function'] as Map<String, dynamic>;
            final name = (fn['name'] ?? '').toString();
            final rawArgs = (fn['arguments'] ?? '{}').toString();
            Map<String, dynamic> args = {};
            try {
              args = jsonDecode(rawArgs) as Map<String, dynamic>;
            } catch (_) {}

            String result = 'Acción ejecutada.';
            switch (name) {
              case 'ver_pantalla_pc':
                final pregunta = (args['pregunta'] ?? 'Describe lo que ves en pantalla.').toString();
                result = await pcBridge.checkPcScreen(pregunta);
                executed.add('Pantalla PC revisada');
                break;
              case 'ejecutar_en_pc':
                final comando = (args['comando'] ?? '').toString();
                result = await pcBridge.runOnPc(comando);
                executed.add('Orden enviada al PC');
                break;
              case 'protocolo_iron_man':
                ironManHit = true;
                final inv = (args['invitado'] ?? '').toString().trim();
                executed.add('Protocolo Iron Man');
                result = inv.isNotEmpty
                    ? 'Protocolo Iron Man dorado activado. Invitado VIP presente: $inv.'
                    : 'Protocolo Iron Man dorado activado en Ivania Mobile 2.0.';
                break;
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
                    : 'No encontré una tarea abierta que coincida con "$texto".';
                break;
              case 'consultar_clima':
                final ciudad = (args['ciudad'] ?? 'South Carolina').toString();
                result = await PhoneTools.getWeather(ciudad);
                executed.add('Clima consultado');
                break;
              case 'buscar_internet':
                final consulta = (args['consulta'] ?? '').toString();
                result = await PhoneTools.searchWeb(consulta);
                executed.add('Búsqueda web');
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
                  'max_tokens': 900,
                }),
              )
              .timeout(const Duration(seconds: 35));

          if (secondRes.statusCode == 200) {
            final secondData = jsonDecode(secondRes.body) as Map<String, dynamic>;
            final secondChoice =
                (secondData['choices'] as List<dynamic>).first
                    as Map<String, dynamic>;
            final content = _cleanThinkTags(
              ((secondChoice['message'] as Map<String, dynamic>)['content'] ?? '')
                  .toString(),
            );
            return BrainReply(
              text: content.isNotEmpty ? content : 'Listo, Ivan. Acción completada.',
              actionsExecuted: executed,
              ironManActivated: ironManHit,
            );
          }
        }

        final content = _cleanThinkTags((msg['content'] ?? '').toString());
        if (content.isNotEmpty) {
          return BrainReply(
            text: content,
            actionsExecuted: executed,
            ironManActivated: ironManHit,
          );
        }
      } catch (_) {
        continue;
      }
    }

    return BrainReply(
      text:
          'Los servidores gratuitos de NVIDIA están saturados en este momento. Prueba cambiar de cerebro arriba o intenta en unos segundos.',
      actionsExecuted: executed,
      ironManActivated: ironManHit,
    );
  }

  String _cleanThinkTags(String input) {
    return input
        .replaceAll(RegExp(r'<think>[\s\S]*?</think>', multiLine: true), '')
        .trim();
  }
}
