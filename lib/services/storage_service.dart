import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ivania_models.dart';

class StorageService {
  static const _keyApiKey = 'nvidia_api_key';
  static const _keyModel = 'ivania_model';
  static const _keyAutoSpeak = 'ivania_auto_speak';
  static const _keyUseNvidiaVoice = 'ivania_use_nvidia_voice';
  static const _keySpeechRate = 'ivania_speech_rate';
  static const _keyMemories = 'ivania_memories_v1';
  static const _keyTasks = 'ivania_tasks_v1';
  static const _keyHistory = 'ivania_history_v1';
  static const _keyPcUrl = 'ivania_pc_url';
  static const _keyPcPin = 'ivania_pc_pin';

  // Modelos NVIDIA NIM activos y verificados (diciembre 2026)
  static const String modelRayo = 'nvidia/nemotron-3.5-bolt-e4b';
  static const String modelAgil = 'nvidia/nemotron-3.5-lightning-30b-a3b';
  static const String modelUltra = 'nvidia/nemotron-3-ultra-550b-a55b';
  static const String modelTitan = 'mistralai/mistral-large-4-1t-a52b';
  static const String modelKimi = 'moonshotai/kimi-k3.1-pro';
  static const String modelVisionVl = 'nvidia/nemotron-3.5-super-vl-120b-a12b';

  static const String defaultPcUrl = 'http://100.64.200.86:8770';
  static const String defaultFastModel = modelAgil;
  static const String defaultDeepModel = modelUltra;

  static const List<String> allValidModels = [
    modelRayo,
    modelAgil,
    modelUltra,
    modelTitan,
    modelKimi,
  ];

  final FlutterSecureStorage _secure = const FlutterSecureStorage();

  Future<String> getApiKey() async {
    return (await _secure.read(key: _keyApiKey) ?? '').trim();
  }

  Future<void> saveApiKey(String value) async {
    await _secure.write(key: _keyApiKey, value: value.trim());
  }

  Future<String> getModel() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_keyModel) ?? modelAgil;
    if (!allValidModels.contains(saved)) {
      await prefs.setString(_keyModel, modelAgil);
      return modelAgil;
    }
    return saved;
  }

  Future<void> saveModel(String model) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyModel, model);
  }

  Future<bool> getAutoSpeak() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyAutoSpeak) ?? true;
  }

  Future<void> saveAutoSpeak(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyAutoSpeak, value);
  }

  Future<bool> getUseNvidiaVoice() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyUseNvidiaVoice) ?? true;
  }

  Future<void> saveUseNvidiaVoice(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyUseNvidiaVoice, value);
  }

  Future<double> getSpeechRate() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble(_keySpeechRate) ?? 0.52;
  }

  Future<void> saveSpeechRate(double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_keySpeechRate, value);
  }

  Future<List<MemoryFact>> loadMemories() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyMemories);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => MemoryFact.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveMemories(List<MemoryFact> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyMemories,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<TaskItem>> loadTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyTasks);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => TaskItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveTasks(List<TaskItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyTasks,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<ChatMessage>> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyHistory);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => ChatMessage.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveHistory(List<ChatMessage> items) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = items.length > 40 ? items.sublist(items.length - 40) : items;
    await prefs.setString(
      _keyHistory,
      jsonEncode(trimmed.map((e) => e.toJson()).toList()),
    );
  }

  Future<String> getPcUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = (prefs.getString(_keyPcUrl) ?? '').trim();
    return saved.isEmpty ? defaultPcUrl : saved;
  }

  Future<void> savePcUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPcUrl, url.trim());
  }

  Future<String> getPcPin() async {
    return (await _secure.read(key: _keyPcPin) ?? '').trim();
  }

  Future<void> savePcPin(String pin) async {
    await _secure.write(key: _keyPcPin, value: pin.trim());
  }

  Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyHistory);
  }
}
