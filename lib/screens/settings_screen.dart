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
  final _pcUrlCtrl = TextEditingController();
  final _pcPinCtrl = TextEditingController();
  bool _testingPc = false;
  String? _pcStatus;
  String _model = StorageService.modelAgil;
  bool _autoSpeak = true;
  bool _useNvidiaVoice = true;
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
    final nvVoice = await widget.storage.getUseNvidiaVoice();
    final rate = await widget.storage.getSpeechRate();
    final pcUrl = await widget.storage.getPcUrl();
    final pcPin = await widget.storage.getPcPin();
    if (!mounted) return;
    setState(() {
      _keyCtrl.text = key;
      _model = model;
      _autoSpeak = speak;
      _useNvidiaVoice = nvVoice;
      _speechRate = rate;
      _pcUrlCtrl.text = pcUrl;
      _pcPinCtrl.text = pcPin;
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
    await widget.storage.saveUseNvidiaVoice(_useNvidiaVoice);
    await widget.storage.saveSpeechRate(_speechRate);
    await widget.storage.savePcUrl(_pcUrlCtrl.text.trim());
    await widget.storage.savePcPin(_pcPinCtrl.text.trim());
    widget.onSettingsChanged();

    final res = await widget.brain.testApiKey(_keyCtrl.text.trim(), _model);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _status = res == 'OK'
          ? 'Conexión exitosa con NVIDIA NIM. Ivania 2.0 lista.'
          : res;
    });
  }

  Future<void> _testPcBridge() async {
    setState(() {
      _testingPc = true;
      _pcStatus = null;
    });
    await widget.storage.savePcUrl(_pcUrlCtrl.text.trim());
    await widget.storage.savePcPin(_pcPinCtrl.text.trim());
    final res = await widget.brain.pcBridge.ping(_pcUrlCtrl.text, _pcPinCtrl.text);
    if (!mounted) return;
    setState(() {
      _testingPc = false;
      _pcStatus = res;
    });
  }

  @override
  void dispose() {
    _keyCtrl.dispose();
    _pcUrlCtrl.dispose();
    _pcPinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF071015),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B1820),
        title: const Text('Ajustes de Ivania 7.0'),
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
            'Cerebro NVIDIA NIM (diciembre 2026)',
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
                  value: StorageService.modelRayo,
                  child: Text('Rayo — Nemotron 3.5 Bolt E4B'),
                ),
                DropdownMenuItem(
                  value: StorageService.modelAgil,
                  child: Text('Ágil — Nemotron 3.5 Lightning 30B (1M)'),
                ),
                DropdownMenuItem(
                  value: StorageService.modelUltra,
                  child: Text('Ultra — Nemotron 3 Ultra 550B (Razonamiento)'),
                ),
                DropdownMenuItem(
                  value: StorageService.modelTitan,
                  child: Text('Titán — Mistral Large 4 (1T Multimodal)'),
                ),
                DropdownMenuItem(
                  value: StorageService.modelKimi,
                  child: Text('Kimi K3.1 Pro (1M Código y 3D)'),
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
            title: const Text(
              'Responder hablando en voz alta',
              style: TextStyle(color: Colors.white),
            ),
            activeTrackColor: const Color(0xFF22D3EE),
            value: _autoSpeak,
            onChanged: (v) => setState(() => _autoSpeak = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Voz neuronal NVIDIA MagpieTTS 4.0',
              style: TextStyle(color: Colors.white),
            ),
            subtitle: const Text(
              'Respaldo automático a voz del teléfono si no hay señal',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
            activeTrackColor: const Color(0xFF10B981),
            value: _useNvidiaVoice,
            onChanged: (v) => setState(() => _useNvidiaVoice = v),
          ),
          const SizedBox(height: 8),
          Text(
            'Velocidad voz nativa: ${(_speechRate * 2).toStringAsFixed(2)}x',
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
            label: Text(_testing ? 'Probando conexión...' : 'Guardar y Probar'),
          ),
          if (_status != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _status!.startsWith('Conexión exitosa')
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
          const SizedBox(height: 24),
          const Text(
            'Puente Remoto con tu PC (Ivania 7.0)',
            style: TextStyle(
              color: Color(0xFF34D399),
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _pcUrlCtrl,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFF0E1D24),
              hintText: 'http://100.64.200.86:8770',
              hintStyle: const TextStyle(color: Colors.white38),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _pcPinCtrl,
            style: const TextStyle(color: Colors.white),
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFF0E1D24),
              hintText: 'PIN de 6 dígitos (sale en tu PC)',
              hintStyle: const TextStyle(color: Colors.white38),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              foregroundColor: const Color(0xFF071015),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onPressed: _testingPc ? null : _testPcBridge,
            icon: _testingPc
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.desktop_windows_rounded),
            label: Text(_testingPc ? 'Conectando al PC...' : 'Probar Puente PC'),
          ),
          if (_pcStatus != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _pcStatus!.startsWith('OK')
                    ? const Color(0xFF0B3B2E)
                    : const Color(0xFF3B1518),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(_pcStatus!, style: const TextStyle(color: Colors.white)),
            ),
          ],
          const SizedBox(height: 24),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.redAccent,
              side: const BorderSide(color: Colors.redAccent),
            ),
            onPressed: () async {
              await widget.onClearHistory();
              if (!context.mounted) return;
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
