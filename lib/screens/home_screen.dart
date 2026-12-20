import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/ivania_models.dart';
import '../services/ivania_brain.dart';
import '../services/storage_service.dart';
import '../services/phone_tools.dart';
import '../services/voice_service.dart';
import 'memory_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final StorageService _storage = StorageService();
  late final IvaniaBrain _brain;
  final VoiceService _voice = VoiceService();
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  late final AnimationController _pulseCtrl;

  List<ChatMessage> _messages = [];
  List<MemoryFact> _memories = [];
  List<TaskItem> _tasks = [];

  bool _listening = false;
  bool _thinking = false;
  bool _autoSpeak = true;
  bool _hasApiKey = false;
  bool _ironManMode = false;
  String _activeModel = StorageService.modelAgil;
  String _liveTranscript = '';

  Color get _accent =>
      _ironManMode ? const Color(0xFFFFB800) : const Color(0xFF22D3EE);

  @override
  void initState() {
    super.initState();
    _brain = IvaniaBrain(_storage);
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final rate = await _storage.getSpeechRate();
    final key = await _storage.getApiKey();
    final speak = await _storage.getAutoSpeak();
    final nvVoice = await _storage.getUseNvidiaVoice();
    final model = await _storage.getModel();
    await _voice.init(speechRate: rate, nvidiaVoice: nvVoice, apiKey: key);

    final mems = await _storage.loadMemories();
    final tasks = await _storage.loadTasks();
    final hist = await _storage.loadHistory();

    if (!mounted) return;
    setState(() {
      _hasApiKey = key.isNotEmpty;
      _autoSpeak = speak;
      _activeModel = model;
      _memories = mems;
      _tasks = tasks;
      _messages = hist;
    });

    if (_messages.isEmpty) {
      final openCount = tasks.where((t) => !t.done).length;
      final greeting = key.isEmpty
          ? 'Hola Ivan. Ya tienes Ivania Mobile 2.0 en tu teléfono. Toca Ajustes arriba a la derecha para pegar tu clave NVIDIA y empezamos.'
          : 'Hola Ivan. Ivania 2 punto 0 en línea con cuatro cerebros NVIDIA, voz Magpie y visión de cámara. Tienes $openCount pendientes abiertos.';
      _appendMessage(ChatMessage(role: 'assistant', text: greeting));
      if (_autoSpeak) {
        await _voice.speak(greeting);
      }
    }
  }

  Future<void> _openIvania7Web() async {
    final url = await _storage.getPcUrl();
    await PhoneTools.openWeb(url.isEmpty ? StorageService.defaultPcUrl : url);
  }

  Future<void> _reloadSettings() async {
    final key = await _storage.getApiKey();
    final speak = await _storage.getAutoSpeak();
    final nvVoice = await _storage.getUseNvidiaVoice();
    final rate = await _storage.getSpeechRate();
    final model = await _storage.getModel();
    await _voice.setSpeechRate(rate);
    _voice.updateConfig(nvidiaVoice: nvVoice, apiKey: key);
    if (!mounted) return;
    setState(() {
      _hasApiKey = key.isNotEmpty;
      _autoSpeak = speak;
      _activeModel = model;
    });
  }

  Future<void> _switchBrain(String modelId, String label) async {
    await _storage.saveModel(modelId);
    if (!mounted) return;
    setState(() => _activeModel = modelId);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Cerebro activo: $label'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _appendMessage(ChatMessage m) {
    setState(() => _messages.add(m));
    _storage.saveHistory(_messages);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent + 140,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _addMemory(String text) async {
    final item = MemoryFact(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      text: text,
    );
    _memories = [item, ..._memories];
    await _storage.saveMemories(_memories);
    if (mounted) setState(() {});
  }

  Future<void> _deleteMemory(String id) async {
    _memories = _memories.where((m) => m.id != id).toList();
    await _storage.saveMemories(_memories);
    if (mounted) setState(() {});
  }

  Future<void> _addTask(String title) async {
    final item = TaskItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
    );
    _tasks = [item, ..._tasks];
    await _storage.saveTasks(_tasks);
    if (mounted) setState(() {});
  }

  Future<void> _toggleTask(String id) async {
    _tasks = _tasks
        .map((t) => t.id == id ? t.copyWith(done: !t.done) : t)
        .toList();
    await _storage.saveTasks(_tasks);
    if (mounted) setState(() {});
  }

  Future<bool> _completeTaskByQuery(String query) async {
    final q = query.toLowerCase();
    bool found = false;
    _tasks = _tasks.map((t) {
      if (!found && !t.done && t.title.toLowerCase().contains(q)) {
        found = true;
        return t.copyWith(done: true);
      }
      return t;
    }).toList();
    if (found) {
      await _storage.saveTasks(_tasks);
      if (mounted) setState(() {});
    }
    return found;
  }

  Future<void> _deleteTask(String id) async {
    _tasks = _tasks.where((t) => t.id != id).toList();
    await _storage.saveTasks(_tasks);
    if (mounted) setState(() {});
  }

  Future<void> _send(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || _thinking) return;

    _inputCtrl.clear();
    await _voice.stopSpeaking();
    _appendMessage(ChatMessage(role: 'user', text: text));
    setState(() => _thinking = true);

    final reply = await _brain.ask(
      userText: text,
      history: _messages,
      memories: _memories,
      tasks: _tasks,
      onAddMemory: _addMemory,
      onAddTask: _addTask,
      onCompleteTask: _completeTaskByQuery,
    );

    if (!mounted) return;
    setState(() {
      _thinking = false;
      if (reply.ironManActivated) _ironManMode = true;
    });

    if (reply.actionsExecuted.isNotEmpty) {
      _appendMessage(
        ChatMessage(
          role: 'system_action',
          text: 'Acciones: ${reply.actionsExecuted.join(' • ')}',
        ),
      );
    }

    _appendMessage(ChatMessage(role: 'assistant', text: reply.text));
    if (_autoSpeak) {
      await _voice.speak(reply.text);
    }
  }

  Future<void> _syncWithPc() async {
    final data = await _brain.pcBridge.syncWithPc(
      memories: _memories,
      tasks: _tasks,
    );
    if (!mounted) return;
    if (data == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Configura el Puente PC en Ajustes primero.')),
      );
      return;
    }
    final pcMems = (data['memories'] as List<dynamic>? ?? []).map((e) => e.toString()).toList();
    final pcTasks = (data['tasks'] as List<dynamic>? ?? []);
    final existingMems = _memories.map((m) => m.text).toSet();
    for (final m in pcMems) {
      if (m.trim().isNotEmpty && !existingMems.contains(m.trim())) {
        _memories.insert(0, MemoryFact(id: DateTime.now().microsecondsSinceEpoch.toString(), text: m.trim()));
        existingMems.add(m.trim());
      }
    }
    final existingTitles = _tasks.map((t) => t.title.toLowerCase()).toSet();
    for (final item in pcTasks) {
      if (item is Map) {
        final title = (item['titulo'] ?? '').toString().trim();
        final done = item['hecho'] == true;
        if (title.isNotEmpty && !existingTitles.contains(title.toLowerCase())) {
          _tasks.insert(0, TaskItem(id: DateTime.now().microsecondsSinceEpoch.toString(), title: title, done: done));
          existingTitles.add(title.toLowerCase());
        }
      }
    }
    await _storage.saveMemories(_memories);
    await _storage.saveTasks(_tasks);
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Memoria y pendientes sincronizados con tu PC.')),
      );
    }
  }

  Future<void> _openVisionSheet() async {
    if (_thinking) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: const Color(0xFF0B1820),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Visión IA (Mistral 1T / Nemotron VL)',
                style: TextStyle(
                  color: _accent,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(Icons.camera_alt_rounded, color: _accent),
                title: const Text('Tomar foto con cámara',
                    style: TextStyle(color: Colors.white)),
                subtitle: const Text('Facturas, listas, etiquetas o pantallas',
                    style: TextStyle(color: Colors.white54, fontSize: 12)),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: Icon(Icons.photo_library_rounded, color: _accent),
                title: const Text('Elegir foto de la galería',
                    style: TextStyle(color: Colors.white)),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return;
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 84,
    );
    if (picked == null) return;

    final bytes = await picked.readAsBytes();
    final typedPrompt = _inputCtrl.text.trim();
    _inputCtrl.clear();

    await _voice.stopSpeaking();
    _appendMessage(
      ChatMessage(
        role: 'user',
        text: typedPrompt.isEmpty
            ? '📷 [Foto enviada para leer / analizar]'
            : '📷 $typedPrompt',
      ),
    );
    setState(() => _thinking = true);

    final reply = await _brain.analyzeImage(
      imageBytes: bytes,
      prompt: typedPrompt,
    );

    if (!mounted) return;
    setState(() => _thinking = false);

    if (reply.actionsExecuted.isNotEmpty) {
      _appendMessage(
        ChatMessage(
          role: 'system_action',
          text: reply.actionsExecuted.join(' • '),
        ),
      );
    }

    _appendMessage(ChatMessage(role: 'assistant', text: reply.text));
    if (_autoSpeak) {
      await _voice.speak(reply.text);
    }
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      await _voice.stopListening();
      setState(() => _listening = false);
      if (_liveTranscript.trim().isNotEmpty) {
        final spoken = _liveTranscript.trim();
        _liveTranscript = '';
        await _send(spoken);
      }
      return;
    }

    setState(() {
      _listening = true;
      _liveTranscript = '';
    });

    final started = await _voice.startListening(
      onResult: (words, isFinal) {
        if (!mounted) return;
        setState(() => _liveTranscript = words);
        if (isFinal && words.trim().isNotEmpty) {
          setState(() => _listening = false);
          final spoken = words.trim();
          _liveTranscript = '';
          _send(spoken);
        }
      },
      onStatus: (status) {
        if (!mounted) return;
        if (status == 'notListening' || status == 'done') {
          setState(() => _listening = false);
        }
      },
    );

    if (!started && mounted) {
      setState(() => _listening = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Activa el permiso de micrófono para hablar con Ivania.'),
        ),
      );
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    _voice.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final openTasks = _tasks.where((t) => !t.done).length;
    return Scaffold(
      backgroundColor: const Color(0xFF071015),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B1820),
        elevation: 0,
        title: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _ironManMode
                    ? const Color(0xFFFFB800)
                    : (_hasApiKey ? const Color(0xFF10B981) : Colors.amber),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              _ironManMode ? 'IVANIA // IRON MAN' : 'Ivania 7.0',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: _ironManMode ? const Color(0xFFFFB800) : Colors.white,
                fontSize: 18,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Abrir Ivania 7.0 (PC)',
            icon: const Icon(Icons.desktop_windows_rounded, color: Color(0xFF22D3EE)),
            onPressed: _openIvania7Web,
          ),
          IconButton(
            tooltip: 'Silenciar voz',
            icon: const Icon(Icons.volume_off_outlined),
            onPressed: () => _voice.stopSpeaking(),
          ),
          IconButton(
            tooltip: 'Memoria y Pendientes',
            icon: Badge(
              isLabelVisible: openTasks > 0,
              label: Text('$openTasks'),
              child: const Icon(Icons.psychology_outlined),
            ),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => MemoryScreen(
                  memories: _memories,
                  tasks: _tasks,
                  onAddMemory: _addMemory,
                  onDeleteMemory: _deleteMemory,
                  onAddTask: _addTask,
                  onToggleTask: _toggleTask,
                  onDeleteTask: _deleteTask,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Ajustes',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SettingsScreen(
                  storage: _storage,
                  brain: _brain,
                  onSettingsChanged: _reloadSettings,
                  onClearHistory: () async {
                    await _storage.clearHistory();
                    if (mounted) setState(() => _messages = []);
                  },
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Selector rápido de 4 cerebros NVIDIA 2026
          Container(
            height: 44,
            color: const Color(0xFF0A151D),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              children: [
                _brainPill('⚡ Rayo', StorageService.modelRayo, 'Rayo (Bolt E4B)'),
                _brainPill('🚀 Ágil 30B', StorageService.modelAgil, 'Ágil (Lightning 30B)'),
                _brainPill('🧠 Ultra 550B', StorageService.modelUltra, 'Ultra (Nemotron 550B)'),
                _brainPill('🌌 Titán 1T', StorageService.modelTitan, 'Titán (Mistral 1T)'),
              ],
            ),
          ),
          // Quick chips
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              children: [
                _actionChip('Ivania 7.0 PC', _openIvania7Web, highlight: true),
                _actionChip(
                  '⚡ Iron Man',
                  () => _send('Activa protocolo Iron Man ahora'),
                  highlight: true,
                ),
                _actionChip('🖥️ Ver PC', () => _send('Revisa la pantalla de mi computadora ahora y dime qué ves')),
                _actionChip('🔄 Sync PC', _syncWithPc),
                _actionChip('📷 Leer Foto', _openVisionSheet),
                _quickChip('Traducir a EN',
                    'Ayúdame a redactar un mensaje profesional en inglés para un cliente de materiales de construcción.'),
                _quickChip('Clima hoy', '¿Cómo está el clima hoy en South Carolina?'),
                _quickChip('Pendientes', 'Dime mis pendientes abiertos.'),
              ],
            ),
          ),
          // Chat history
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              itemCount: _messages.length + (_thinking ? 1 : 0),
              itemBuilder: (_, idx) {
                if (_thinking && idx == _messages.length) {
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: _accent,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Text('Ivania está procesando en NVIDIA...',
                              style: TextStyle(color: Colors.white60)),
                        ],
                      ),
                    ),
                  );
                }

                final m = _messages[idx];
                if (m.role == 'system_action') {
                  return Center(
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0E2930),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        m.text,
                        style: TextStyle(color: _accent, fontSize: 12),
                      ),
                    ),
                  );
                }

                final isUser = m.role == 'user';
                return Align(
                  alignment:
                      isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.84,
                    ),
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: isUser
                          ? (_ironManMode
                              ? const Color(0xFF4A3106)
                              : const Color(0xFF155E75))
                          : const Color(0xFF0F2028),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isUser
                            ? _accent.withValues(alpha: 0.45)
                            : Colors.white12,
                      ),
                    ),
                    child: SelectableText(
                      m.text,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        height: 1.35,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (_listening || _liveTranscript.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: const Color(0xFF0B2530),
              child: Text(
                _liveTranscript.isEmpty
                    ? 'Escuchando... habla ahora'
                    : _liveTranscript,
                style: TextStyle(
                  color: _accent,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          // Bottom voice orb + camera + text bar
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
              color: const Color(0xFF0B1820),
              child: Row(
                children: [
                  AnimatedBuilder(
                    animation: _pulseCtrl,
                    builder: (_, child) {
                      final glow =
                          _listening ? 8.0 + (_pulseCtrl.value * 10) : 0.0;
                      return Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: _listening
                              ? [
                                  BoxShadow(
                                    color: _accent.withValues(alpha: 0.65),
                                    blurRadius: glow,
                                    spreadRadius: 2,
                                  )
                                ]
                              : [],
                        ),
                        child: child,
                      );
                    },
                    child: InkWell(
                      onTap: _toggleMic,
                      borderRadius: BorderRadius.circular(32),
                      child: CircleAvatar(
                        radius: 24,
                        backgroundColor: _listening ? Colors.redAccent : _accent,
                        child: Icon(
                          _listening ? Icons.stop : Icons.mic,
                          color: _listening
                              ? Colors.white
                              : const Color(0xFF071015),
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'Cámara / Foto Visión IA',
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFF10222C),
                      foregroundColor: _accent,
                    ),
                    icon: const Icon(Icons.camera_alt_rounded),
                    onPressed: _openVisionSheet,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      style: const TextStyle(color: Colors.white),
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      decoration: InputDecoration(
                        hintText: 'Háblale o escríbele a Ivania...',
                        hintStyle: const TextStyle(color: Colors.white38),
                        filled: true,
                        fillColor: const Color(0xFF10222C),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 11),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: const Color(0xFF071015),
                    ),
                    icon: const Icon(Icons.send_rounded),
                    onPressed: () => _send(_inputCtrl.text),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _brainPill(String label, String modelId, String fullLabel) {
    final selected = _activeModel == modelId;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        selected: selected,
        showCheckmark: false,
        selectedColor: _accent,
        backgroundColor: const Color(0xFF0F2028),
        side: BorderSide(
          color: selected ? _accent : Colors.white24,
          width: 0.8,
        ),
        label: Text(
          label,
          style: TextStyle(
            color: selected ? const Color(0xFF071015) : Colors.white70,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
        onSelected: (_) => _switchBrain(modelId, fullLabel),
      ),
    );
  }

  Widget _actionChip(String label, VoidCallback onTap, {bool highlight = false}) {
    final border = highlight ? const Color(0xFFFFB800) : _accent;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        backgroundColor:
            highlight ? const Color(0xFF2E2005) : const Color(0xFF0E1D24),
        side: BorderSide(color: border, width: 0.8),
        label: Text(
          label,
          style: TextStyle(
            color: highlight ? const Color(0xFFFFB800) : Colors.white,
            fontSize: 12.5,
            fontWeight: highlight ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        onPressed: onTap,
      ),
    );
  }

  Widget _quickChip(String label, String prompt) {
    return _actionChip(label, () => _send(prompt));
  }
}
