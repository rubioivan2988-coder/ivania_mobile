import 'package:flutter/material.dart';
import '../services/ivania_brain.dart';
import '../services/storage_service.dart';

class SettingsScreen extends StatefulWidget {
  final StorageService storage;
  final IvaniaBrain brain;
  final VoidCallback onSettingsChanged;
  final Future<void> Function() onClearHistory;

  const SettingsScreen({
    super.key,
    required this.storage,
    required this.brain,
    required this.onSettingsChanged,
    required this.onClearHistory,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _keyCtrl = TextEditingController();
  String _model = StorageService.defaultFastModel;
  bool _autoSpeak = true;
  double _speechRate = 0.52;
  bool _testing = false;
  bool _obscure = true;
  String? _status;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final key = await widget.storage.getApiKey();
    final model = await widget.storage.getModel();
    final speak = await widget.storage.getAutoSpeak();
    final rate = await widget.storage.getSpeechRate();
    if (!mounted) return;
    setState(() {
      _keyCtrl.text = key;
      _model = model;
      _autoSpeak = speak;
      _speechRate = rate;
    });
  }

  Future<void> _saveAndTest() async {
    setState(() {
      _testing = true;
      _status = null;
    });
    await widget.storage.saveApiKey(_keyCtrl.text.trim());
    await widget.storage.saveModel(_model);
    await widget.storage.saveAutoSpeak(_autoSpeak);
    await widget.storage.saveSpeechRate(_speechRate);
    widget.onSettingsChanged();

    final res = await widget.brain.testApiKey(_keyCtrl.text.trim(), _model);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _status = res == 'OK'
          ? 'ConexiÃ³n exitosa con NVIDIA NIM. Ivania lista.'
          : res;
    });
  }

  @override
  void dispose() {
    _keyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF071015),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B1820),
        title: const Text('Ajustes de Ivania'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Clave NVIDIA NIM (gratis)',
            style: TextStyle(
              color: Color(0xFF22D3EE),
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _keyCtrl,
            obscureText: _obscure,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFF0E1D24),
              hintText: 'nvapi-...',
              hintStyle: const TextStyle(color: Colors.white38),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure ? Icons.visibility : Icons.visibility_off,
                  color: Colors.white70,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Modo de Inteligencia',
            style: TextStyle(
              color: Color(0xFF22D3EE),
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF0E1D24),
              borderRadius: BorderRadius.circular(12),
            ),
            child: DropdownButton<String>(
              value: _model,
              isExpanded: true,
              dropdownColor: const Color(0xFF0E1D24),
              underline: const SizedBox.shrink(),
              style: const TextStyle(color: Colors.white),
              items: const [
                DropdownMenuItem(
                  value: StorageService.defaultFastModel,
                  child: Text('RÃ¡pida + Herramientas (Nemotron 3.5 Lightning)'),
                ),
                DropdownMenuItem(
                  value: StorageService.defaultDeepModel,
                  child: Text('Razonamiento Profundo (Kimi K3.1 Pro)'),
                ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _model = v);
              },
            ),
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Responder hablando en voz alta (TTS)',
                style: TextStyle(color: Colors.white)),
            activeColor: const Color(0xFF22D3EE),
            value: _autoSpeak,
            onChanged: (v) => setState(() => _autoSpeak = v),
          ),
          const SizedBox(height: 8),
          Text(
            'Velocidad de voz: ${(_speechRate * 2).toStringAsFixed(2)}x',
            style: const TextStyle(color: Colors.white70),
          ),
          Slider(
            value: _speechRate,
            min: 0.35,
            max: 0.70,
            activeColor: const Color(0xFF22D3EE),
            onChanged: (v) => setState(() => _speechRate = v),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF22D3EE),
              foregroundColor: const Color(0xFF071015),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _testing ? null : _saveAndTest,
            icon: _testing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_circle_outline),
            label: Text(_testing ? 'Probando conexiÃ³n...' : 'Guardar y Probar'),
          ),
          if (_status != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _status!.startsWith('ConexiÃ³n exitosa')
                    ? const Color(0xFF0B3B2E)
                    : const Color(0xFF3B1518),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _status!,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
          const SizedBox(height: 28),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.redAccent,
              side: const BorderSide(color: Colors.redAccent),
            ),
            onPressed: () async {
              await widget.onClearHistory();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Historial de chat borrado.')),
              );
            },
            icon: const Icon(Icons.delete_sweep),
            label: const Text('Limpiar historial del chat'),
          ),
        ],
      ),
    );
  }
}

