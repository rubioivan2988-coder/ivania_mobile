import 'package:flutter/material.dart';
import '../models/ivania_models.dart';

class MemoryScreen extends StatefulWidget {
  final List<MemoryFact> memories;
  final List<TaskItem> tasks;
  final Future<void> Function(String text) onAddMemory;
  final Future<void> Function(String id) onDeleteMemory;
  final Future<void> Function(String title) onAddTask;
  final Future<void> Function(String id) onToggleTask;
  final Future<void> Function(String id) onDeleteTask;

  const MemoryScreen({
    super.key,
    required this.memories,
    required this.tasks,
    required this.onAddMemory,
    required this.onDeleteMemory,
    required this.onAddTask,
    required this.onToggleTask,
    required this.onDeleteTask,
  });

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _showAddDialog(bool isTask) async {
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0E1D24),
        title: Text(
          isTask ? 'Nuevo pendiente' : 'Nuevo recuerdo para Ivania',
          style: const TextStyle(color: Colors.white),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: isTask
                ? 'Ej: Subir APK #3 a Google Play'
                : 'Ej: Mi empresa se llama RubioIIA Services LLC',
            hintStyle: const TextStyle(color: Colors.white54),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (result != null && result.isNotEmpty) {
      if (isTask) {
        await widget.onAddTask(result);
      } else {
        await widget.onAddMemory(result);
      }
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF071015),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B1820),
        title: const Text('Memoria y Pendientes'),
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: const Color(0xFF22D3EE),
          tabs: [
            Tab(text: 'Pendientes (${widget.tasks.where((t) => !t.done).length})'),
            Tab(text: 'Memoria (${widget.memories.length})'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF22D3EE),
        foregroundColor: const Color(0xFF071015),
        onPressed: () => _showAddDialog(_tabs.index == 0),
        icon: const Icon(Icons.add),
        label: Text(_tabs.index == 0 ? 'Pendiente' : 'Recuerdo'),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          widget.tasks.isEmpty
              ? const Center(
                  child: Text(
                    'Sin pendientes. Puedes decirle a Ivania:\n"Anota pendiente: revisar Google Play"',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white60),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: widget.tasks.length,
                  itemBuilder: (_, i) {
                    final t = widget.tasks[i];
                    return Card(
                      color: const Color(0xFF0E1D24),
                      child: ListTile(
                        leading: Checkbox(
                          value: t.done,
                          activeColor: const Color(0xFF10B981),
                          onChanged: (_) async {
                            await widget.onToggleTask(t.id);
                            if (mounted) setState(() {});
                          },
                        ),
                        title: Text(
                          t.title,
                          style: TextStyle(
                            color: t.done ? Colors.white38 : Colors.white,
                            decoration: t.done
                                ? TextDecoration.lineThrough
                                : TextDecoration.none,
                          ),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.redAccent),
                          onPressed: () async {
                            await widget.onDeleteTask(t.id);
                            if (mounted) setState(() {});
                          },
                        ),
                      ),
                    );
                  },
                ),
          widget.memories.isEmpty
              ? const Center(
                  child: Text(
                    'Sin recuerdos guardados aun.\nDile a Ivania: "Recuerda que..."',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white60),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: widget.memories.length,
                  itemBuilder: (_, i) {
                    final m = widget.memories[i];
                    return Card(
                      color: const Color(0xFF0E1D24),
                      child: ListTile(
                        leading: const Icon(Icons.psychology,
                            color: Color(0xFF22D3EE)),
                        title: Text(m.text,
                            style: const TextStyle(color: Colors.white)),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.redAccent),
                          onPressed: () async {
                            await widget.onDeleteMemory(m.id);
                            if (mounted) setState(() {});
                          },
                        ),
                      ),
                    );
                  },
                ),
        ],
      ),
    );
  }
}

