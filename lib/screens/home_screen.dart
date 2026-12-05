import 'package:flutter/material.dart';
import '../models/ivania_models.dart';
import '../services/ivania_brain.dart';
import '../services/storage_service.dart';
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
  String _liveTranscript = '';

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
    await _voice.init(speechRate: rate);
    final key = await _storage.getApiKey();
    final speak = await _storage.getAutoSpeak();
    final mems = await _storage.loadMemories();
    final tasks = await _storage.loadTasks();
    final hist = await _storage.loadHistory();

    if (!mounted) return;
    setState(() {
      _hasApiKey = key.isNotEmpty;
      _autoSpeak = speak;
      _memories = mems;
      _tasks = tasks;
      _messages = hist;
    });

    if (_messages.isEmpty) {
      final openCount = tasks.where((t) => !t.done).length;
      final greeting = key.isEmpty
          ? 'Hola Ivan. Ya estoy en tu teléfono. Toca el ícono de Ajustes arriba a la derecha para pegar tu clave de NVIDIA una sola vez y empezamos.'
          : 'Hola Ivan. Ivania Mobile en línea. Tienes $openCount pendientes abiertos. Toca el micrófono y dime qué necesitas.';
      _appendMessage(ChatMessage(role: 'assistant', text: greeting));
      if (_autoSpeak) {
        await _voice.speak(greeting);
      }
    }
  }

  Future<void> _reloadSettings() async {
    final key = await _storage.getApiKey();
    final speak = await _storage.getAutoSpeak();
    final rate = await _storage.getSpeechRate();
    await _voice.setSpeechRate(rate);
    if (!mounted) return;
    setState(() {
      _hasApiKey = key.isNotEmpty;
      _autoSpeak = speak;
    });
  }

  void _appendMessage(ChatMessage m) {
    setState(() => _messages.add(m));
    _storage.saveHistory(_messages);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent + 120,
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
    setState(() => _thinking = false);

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
                color: _hasApiKey ? const Color(0xFF10B981) : Colors.amber,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Ivania AI',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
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
          // Quick chips
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              children: [
                _quickChip('Resumen de hoy',
                    'Dame un resumen rápido de mis pendientes y cómo vamos hoy.'),
                _quickChip('Clima hoy', '¿Cómo está el clima hoy en South Carolina?'),
                _quickChip('Mis pendientes', 'Dime mis pendientes abiertos.'),
                _quickChip('Noticias IA', 'Busca en internet las noticias de hoy sobre inteligencia artificial.'),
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
                  return const Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF22D3EE),
                            ),
                          ),
                          SizedBox(width: 10),
                          Text('Ivania está pensando...',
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
                        style: const TextStyle(
                            color: Color(0xFF22D3EE), fontSize: 12),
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
                      maxWidth: MediaQuery.of(context).size.width * 0.82,
                    ),
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: isUser
                          ? const Color(0xFF155E75)
                          : const Color(0xFF0F2028),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isUser
                            ? const Color(0xFF22D3EE).withValues(alpha: 0.4)
                            : Colors.white12,
                      ),
                    ),
                    child: Text(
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
                style: const TextStyle(
                    color: Color(0xFF22D3EE), fontStyle: FontStyle.italic),
              ),
            ),
          // Bottom voice orb + text bar
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              color: const Color(0xFF0B1820),
              child: Row(
                children: [
                  AnimatedBuilder(
                    animation: _pulseCtrl,
                    builder: (_, child) {
                      final glow = _listening ? 8.0 + (_pulseCtrl.value * 10) : 0.0;
                      return Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: _listening
                              ? [
                                  BoxShadow(
                                    color: const Color(0xFF22D3EE)
                                        .withValues(alpha: 0.6),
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
                        radius: 26,
                        backgroundColor: _listening
                            ? Colors.redAccent
                            : const Color(0xFF22D3EE),
                        child: Icon(
                          _listening ? Icons.stop : Icons.mic,
                          color: _listening
                              ? Colors.white
                              : const Color(0xFF071015),
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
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
                            horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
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

  Widget _quickChip(String label, String prompt) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        backgroundColor: const Color(0xFF0E1D24),
        side: const BorderSide(color: Color(0xFF22D3EE), width: 0.6),
        label: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12.5)),
        onPressed: () => _send(prompt),
      ),
    );
  }
}
