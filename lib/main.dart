import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/link.dart';

import 'modules/widgets/action_button.dart';
import 'modules/widgets/meter_line.dart';
import 'modules/widgets/section_card.dart';

void main() => runApp(const HausConsoleApp());

class HausConsoleApp extends StatelessWidget {
  const HausConsoleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Haus Console',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF7C3AED),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF0B0B12),
      ),
      home: const HausConsoleHome(),
    );
  }
}

class HausConsoleHome extends StatefulWidget {
  const HausConsoleHome({super.key});

  @override
  State<HausConsoleHome> createState() => _HausConsoleHomeState();
}

class _HausConsoleHomeState extends State<HausConsoleHome> {
  Map<String, dynamic>? state;
  bool loading = true;
  String? error;
  Timer? timer;

  final moods = ['playful', 'focused', 'feral calm', 'cozy', 'chaotic'];
  String mood = 'playful';
  int energy = 7;
  int chaosUrge = 8;
  int socialBite = 6;
  final TextEditingController taskController = TextEditingController();

  @override
  void initState() {
    super.initState();
    fetchState();
    timer = Timer.periodic(const Duration(seconds: 8), (_) => fetchState(silent: true));
  }

  @override
  void dispose() {
    timer?.cancel();
    taskController.dispose();
    super.dispose();
  }

  Future<void> fetchState({bool silent = false}) async {
    try {
      final res = await http.get(Uri.parse('/api/state'));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception('HTTP ${res.statusCode}');
      }
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        state = json;
        loading = false;
        error = null;
      });
    } catch (e) {
      if (!mounted || silent) return;
      setState(() {
        loading = false;
        error = e.toString();
      });
    }
  }

  Future<void> postPulse({bool selfDecide = false}) async {
    final payload = {
      'timestamp': DateTime.now().toIso8601String(),
      'mood': mood,
      'energy': energy,
      'chaosUrge': chaosUrge,
      'socialBite': socialBite,
      'note': _pulseNote(),
      'selfDecide': selfDecide,
    };
    await http.post(
      Uri.parse('/api/pulse'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    await fetchState();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          selfDecide
              ? 'Gespeichert: "entscheide selbst" ist aktiv.'
              : 'Pulse gespeichert.',
        ),
      ),
    );
  }

  String _pulseNote() {
    if (chaosUrge >= 8 && energy >= 7) {
      return 'Heute knistert es. Fokus + Funken sind gleichzeitig online.';
    }
    if (energy <= 3) {
      return 'Niedrige Energie. Lieber sauber, ruhig, präzise.';
    }
    return 'Stabiler Hausmodus, kontrolliertes Chaos möglich.';
  }

  String _energyText() {
    if (energy <= 3) return 'low → kurze Sprints, keine Overload-Tasks';
    if (energy <= 7) return 'medium → normaler Flow, gut für Fokusblöcke';
    return 'high → pushen erlaubt, tiefe Arbeit + Experimente';
  }

  String _chaosText() {
    if (chaosUrge <= 3) return 'controlled → eher Struktur als Funken';
    if (chaosUrge <= 7) return 'spicy → kreativer Druck, aber mit Leitplanken';
    return 'extreme-ready → Chaos++ kann freigeschaltet werden';
  }

  String _biteText() {
    if (socialBite <= 3) return 'soft → gentle reminders, wenig Tease';
    if (socialBite <= 7) return 'normal → klar + frech ausbalanciert';
    return 'sharp → mehr Biss, direktere Pushes';
  }

  Future<void> quickAction(String action) async {
    await http.post(
      Uri.parse('/api/action'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'action': action, 'timestamp': DateTime.now().toIso8601String()}),
    );
    await fetchState();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Action gesetzt: $action')));
  }

  Future<void> addTask() async {
    final title = taskController.text.trim();
    if (title.isEmpty) return;
    await http.post(
      Uri.parse('/api/tasks'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'title': title, 'status': 'open'}),
    );
    taskController.clear();
    await fetchState();
  }

  Future<void> moveTask(String id, String status) async {
    await http.post(
      Uri.parse('/api/tasks/move'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'id': id, 'status': status}),
    );
    await fetchState();
  }

  Future<void> deleteTask(String id) async {
    await http.post(
      Uri.parse('/api/tasks/delete'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'id': id}),
    );
    await fetchState();
  }

  Widget taskCard(Map<String, dynamic> t) {
    final status = (t['status'] ?? 'open').toString();
    final id = (t['id'] ?? '').toString();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text((t['title'] ?? '').toString()),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (status != 'open')
                  OutlinedButton(onPressed: () => moveTask(id, status == 'doing' ? 'open' : 'doing'), child: const Text('←')),
                if (status != 'done')
                  OutlinedButton(onPressed: () => moveTask(id, status == 'open' ? 'doing' : 'done'), child: const Text('→')),
                OutlinedButton(onPressed: () => deleteTask(id), child: const Text('Delete')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget taskColumn(String title, String status, List<Map<String, dynamic>> tasks, {bool expand = false}) {
    final filtered = tasks.where((e) => (e['status'] ?? 'open') == status).toList();
    final child = Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF151A2A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF2E3650)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (filtered.isEmpty)
            const Text('Keine Tasks', style: TextStyle(color: Colors.white70))
          else
            ...filtered.map(taskCard),
        ],
      ),
    );
    return expand ? Expanded(child: child) : child;
  }

  @override
  Widget build(BuildContext context) {
    final nerv = state?['nervMode'] as Map<String, dynamic>?;
    final pulse = state?['pulse'] as Map<String, dynamic>?;
    final actions = (state?['actions'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
    final tasks = (state?['tasks'] as List?)?.cast<Map<String, dynamic>>() ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Haus Console 😈'),
        actions: [
          IconButton(onPressed: fetchState, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(child: Text('Fehler: $error'))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    SectionCard(
                      title: 'Nerv-o-Meter (live)',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nerv == null
                                ? 'Noch kein Check-in.'
                                : 'Stress: ${nerv['stressLevel']}  •  Mode: ${nerv['mode']}\nDon\'t poke me: ${nerv['dontPokeMe']}\nZeit: ${nerv['timestamp'] ?? '-'}',
                          ),
                          const SizedBox(height: 10),
                          Link(
                            uri: Uri.parse('http://100.110.55.52:18081'),
                            target: LinkTarget.blank,
                            builder: (context, openLink) => FilledButton.icon(
                              onPressed: openLink,
                              icon: const Icon(Icons.speed),
                              label: const Text('Zum Nerv-o-Meter wechseln'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SectionCard(
                      title: 'Haus Garden Vault',
                      child: Link(
                        uri: Uri.parse('http://100.110.55.52:18083'),
                        target: LinkTarget.blank,
                        builder: (context, openLink) => FilledButton.icon(
                          onPressed: openLink,
                          icon: const Icon(Icons.menu_book),
                          label: const Text('Zur Haus Garden Web App'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SectionCard(
                      title: 'Pulse',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pulse == null
                                ? 'Noch kein Pulse gespeichert.'
                                : 'Mood: ${pulse['mood']}  •  Energy: ${pulse['energy']}  •  Chaos: ${pulse['chaosUrge']}  •  Bite: ${pulse['socialBite']}\nSelf-decide: ${pulse['selfDecide'] == true ? 'ON' : 'OFF'}\n${pulse['note'] ?? ''}',
                          ),
                          const SizedBox(height: 14),
                          DropdownButtonFormField<String>(
                            initialValue: mood,
                            items: moods
                                .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                                .toList(),
                            onChanged: (v) => setState(() => mood = v ?? mood),
                            decoration: const InputDecoration(labelText: 'Mood'),
                          ),
                          MeterLine(label: 'Energy', value: energy, description: _energyText()),
                          Slider(
                            value: energy.toDouble(),
                            min: 0,
                            max: 10,
                            divisions: 10,
                            label: 'Energy $energy',
                            onChanged: (v) => setState(() => energy = v.round()),
                          ),
                          MeterLine(label: 'Chaos Urge', value: chaosUrge, description: _chaosText()),
                          Slider(
                            value: chaosUrge.toDouble(),
                            min: 0,
                            max: 10,
                            divisions: 10,
                            label: 'Chaos $chaosUrge',
                            onChanged: (v) => setState(() => chaosUrge = v.round()),
                          ),
                          MeterLine(label: 'Social Bite', value: socialBite, description: _biteText()),
                          Slider(
                            value: socialBite.toDouble(),
                            min: 0,
                            max: 10,
                            divisions: 10,
                            label: 'Bite $socialBite',
                            onChanged: (v) => setState(() => socialBite = v.round()),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton(
                                onPressed: postPulse,
                                child: const Text('Pulse speichern'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => postPulse(selfDecide: true),
                                icon: const Icon(Icons.auto_fix_high),
                                label: const Text('Entscheide selbst'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SectionCard(
                      title: 'Quick Actions',
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ActionButton(label: 'Chaos++', onPressed: () => quickAction('Chaos++')),
                          ActionButton(label: 'Calm Mode', onPressed: () => quickAction('Calm Mode')),
                          ActionButton(label: 'DontPokeMe ON', onPressed: () => quickAction('DontPokeMe ON')),
                          ActionButton(label: 'Daily Check-in', onPressed: () => quickAction('Daily Check-in')),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SectionCard(
                      title: 'Tasks (Open / Doing / Done)',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: taskController,
                                  decoration: const InputDecoration(
                                    hintText: 'Neue Aufgabe hinzufügen...',
                                  ),
                                  onSubmitted: (_) => addTask(),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(onPressed: addTask, child: const Text('Add')),
                            ],
                          ),
                          const SizedBox(height: 10),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              if (constraints.maxWidth < 860) {
                                return Column(
                                  children: [
                                    taskColumn('🟦 Open', 'open', tasks),
                                    const SizedBox(height: 8),
                                    taskColumn('🟨 Doing', 'doing', tasks),
                                    const SizedBox(height: 8),
                                    taskColumn('🟩 Done', 'done', tasks),
                                  ],
                                );
                              }
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  taskColumn('🟦 Open', 'open', tasks, expand: true),
                                  const SizedBox(width: 8),
                                  taskColumn('🟨 Doing', 'doing', tasks, expand: true),
                                  const SizedBox(width: 8),
                                  taskColumn('🟩 Done', 'done', tasks, expand: true),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SectionCard(
                      title: 'Recent Actions',
                      child: Text(
                        actions.isEmpty
                            ? 'Noch keine Actions.'
                            : actions
                                .take(6)
                                .map((a) => '- ${a['timestamp'] ?? ''} • ${a['action'] ?? ''}')
                                .join('\n'),
                      ),
                    ),
                  ],
                ),
    );
  }

}
