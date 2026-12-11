import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Personal Workout',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF006B54)),
      ),
      home: const TodayWorkoutPage(),
    );
  }
}

class _Exercise {
  const _Exercise(this.id, this.name, {required this.sets, required this.reps});

  final String id;
  final String name;
  final int sets;
  final int reps;
}

class TodayWorkoutPage extends StatefulWidget {
  const TodayWorkoutPage({super.key});

  @override
  State<TodayWorkoutPage> createState() => _TodayWorkoutPageState();
}

class _TodayWorkoutPageState extends State<TodayWorkoutPage> {
  static const _storageKey = 'today_workout';
  static const _exercises = [
    _Exercise('squat', 'Agachamento', sets: 3, reps: 12),
    _Exercise('push_up', 'Flexão de braços', sets: 3, reps: 10),
    _Exercise('dumbbell_row', 'Remada com halteres', sets: 3, reps: 12),
  ];

  final _completedSets = {for (final exercise in _exercises) exercise: <int>{}};
  SharedPreferences? _preferences;
  Future<void> _pendingSave = Future<void>.value();
  bool _loadFailed = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _restoreWorkout();
  }

  Future<void> _restoreWorkout() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.reload();
      final saved = preferences.getString(_storageKey);
      final data = saved == null ? null : jsonDecode(saved);
      if (!mounted) return;

      setState(() {
        if (data case {
          'completedSets': final Map sets,
          'finished': final bool finished,
        }) {
          for (final exercise in _exercises) {
            if (sets[exercise.id] case final List savedSets) {
              _completedSets[exercise]!.addAll(
                savedSets.whereType<int>().where(
                  (set) => set >= 1 && set <= exercise.sets,
                ),
              );
            }
          }
          _finished =
              finished && _completedSets.values.any((sets) => sets.isNotEmpty);
        }
        _preferences = preferences;
      });
    } on Exception {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  void _saveWorkout() {
    final snapshot = jsonEncode({
      'finished': _finished,
      'completedSets': {
        for (final entry in _completedSets.entries)
          entry.key.id: entry.value.toList(),
      },
    });
    final preferences = _preferences!;
    _pendingSave = _pendingSave.then((_) async {
      try {
        if (await preferences.setString(_storageKey, snapshot)) return;
      } on Exception {
        // Report platform storage failures in the same way as a failed write.
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Não foi possível salvar o treino.'),
          action: SnackBarAction(
            label: 'Tentar novamente',
            onPressed: _saveWorkout,
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_preferences == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Treino de hoje')),
        body: Center(
          child: _loadFailed
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Não foi possível carregar o treino.'),
                    TextButton(
                      onPressed: () {
                        setState(() => _loadFailed = false);
                        _restoreWorkout();
                      },
                      child: const Text('Tentar novamente'),
                    ),
                  ],
                )
              : const CircularProgressIndicator(),
        ),
      );
    }

    final theme = Theme.of(context);
    final planned = _exercises.fold(0, (sum, exercise) => sum + exercise.sets);
    final completed = _completedSets.values.fold(
      0,
      (sum, sets) => sum + sets.length,
    );
    final showFinish = !_finished;

    return Scaffold(
      appBar: AppBar(
        title: Text(_finished ? 'Resumo do treino' : 'Treino de hoje'),
      ),
      body: SafeArea(
        bottom: _finished,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              children: [
                Card(
                  margin: EdgeInsets.zero,
                  color: theme.colorScheme.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _finished
                              ? (completed == planned
                                    ? 'Treino completo'
                                    : 'Treino parcial')
                              : 'Progresso do treino',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$completed de $planned séries',
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 12),
                        LinearProgressIndicator(
                          value: completed / planned,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ],
                    ),
                  ),
                ),
                for (final exercise in _exercises) _exerciseCard(exercise),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: showFinish
          ? SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Align(
                alignment: Alignment.center,
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 528),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: completed == 0
                          ? null
                          : () {
                              setState(() => _finished = true);
                              _saveWorkout();
                            },
                      child: const Text('Finalizar treino'),
                    ),
                  ),
                ),
              ),
            )
          : null,
    );
  }

  Widget _exerciseCard(_Exercise exercise) {
    final textTheme = Theme.of(context).textTheme;
    final completed = _completedSets[exercise]!;

    return Card.outlined(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(exercise.name, style: textTheme.titleMedium),
            if (!_finished)
              Text(
                '${exercise.sets} séries × ${exercise.reps} repetições',
                style: textTheme.bodyMedium,
              ),
            const SizedBox(height: 8),
            Text(
              '${completed.length} de ${exercise.sets} séries',
              style: textTheme.labelLarge,
            ),
            if (!_finished)
              Wrap(
                spacing: 8,
                children: [
                  for (var set = 1; set <= exercise.sets; set++)
                    FilterChip(
                      label: Text('Série $set'),
                      tooltip: '${exercise.name}, série $set',
                      selected: completed.contains(set),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            completed.add(set);
                          } else {
                            completed.remove(set);
                          }
                        });
                        _saveWorkout();
                      },
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
