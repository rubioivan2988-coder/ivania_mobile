import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ivania_models.dart';

class StorageService {
  static const _keyApiKey = 'nvidia_api_key';
  static const _keyModel = 'ivania_model';
  static const _keyAutoSpeak = 'ivania_auto_speak';
  static const _keySpeechRate = 'ivania_speech_rate';
  static const _keyMemories = 'ivania_memories_v1';
  static const _keyTasks = 'ivania_tasks_v1';
  static const _keyHistory = 'ivania_history_v1';

  static const String defaultFastModel = 'nvidia/nemotron-3.5-lightning-30b-a3b';
  static const String defaultDeepModel = 'moonshotai/kimi-k3.1-pro';

  final FlutterSecureStorage _secure = const FlutterSecureStorage();

  Future<String> getApiKey() async {
    return (await _secure.read(key: _keyApiKey) ?? '').trim();
  }

  Future<void> saveApiKey(String value) async {
    await _secure.write(key: _keyApiKey, value: value.trim());
  }

  Future<String> getModel() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyModel) ?? defaultFastModel;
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

  Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyHistory);
  }
}

