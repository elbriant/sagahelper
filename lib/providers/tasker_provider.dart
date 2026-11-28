import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/models/task.dart';
import 'package:sagahelper/models/tasker.dart';

/// Fase R26: plazo por defecto del watchdog de tareas. Si una tarea sigue
/// activa sin completarse ni recibir progreso durante este tiempo, se marca
/// en error y se retira. Por encima del peor caso del perfil datos
/// (15 s × 4 intentos + backoff ≈ 64 s) para no matar flujos legítimos.
const Duration kTaskWatchdogTimeout = Duration(seconds: 90);

/// Fase R26: plazo del watchdog para la descarga de gamedata: puede tardar
/// minutos en conexiones lentas; se reinicia en cada `updateTask` (arranque
/// y fin de cada archivo), así que solo salta si el progreso se detiene.
const Duration kTaskWatchdogDownload = Duration(minutes: 5);

final taskerProvider = NotifierProvider<TaskerNotifier, Tasker>(TaskerNotifier.new);

class TaskerNotifier extends Notifier<Tasker> {
  // Fase R26: watchdog por tarea → plazo asignado y su timer.
  final Map<String, Duration> _watchdogTimeouts = {};
  final Map<String, Timer> _watchdogs = {};

  @override
  build() {
    ref.onDispose(_cancelAllWatchdogs);
    return const Tasker();
  }

  /// Adds a new task and returns its ID.
  ///
  /// Fase R26: [watchdog] (por defecto [kTaskWatchdogTimeout]) es el plazo
  /// máximo que la tarea puede estar activa sin progreso; al expirar se marca
  /// en error y se retira (antes una tarea sin `timedRemoveTask` explícito
  /// quedaba en la cola para siempre → GlobalNotifier girando eterno).
  String addTask(String message, {Duration? watchdog}) {
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final newTask = Task(id: id, message: message);

    state = state.copyWith(
      taskQueue: [...state.taskQueue, newTask],
    );

    _armWatchdog(id, watchdog ?? kTaskWatchdogTimeout);

    return id;
  }

  /// Updates an existing task and returns its ID
  String updateTask(String id, String message) {
    final index = state.taskQueue.indexWhere((task) => task.id == id);
    if (index == -1) return id;

    final updatedTask = state.taskQueue[index].copyWith(message: message);
    final newQueue = List<Task>.from(state.taskQueue);
    newQueue[index] = updatedTask;

    state = state.copyWith(taskQueue: newQueue);

    // Fase R26: hubo progreso → se reinicia el plazo del watchdog con el
    // plazo asignado a ESTA tarea (download usa uno más largo).
    _armWatchdog(id, _watchdogTimeouts[id] ?? kTaskWatchdogTimeout);

    return id;
  }

  /// Removes a task by ID
  void removeTask(String id) {
    _disarmWatchdog(id);
    state = state.copyWith(
      taskQueue: state.taskQueue.where((task) => task.id != id).toList(),
    );
  }

  /// Removes a task by ID with a delay
  Future<void> timedRemoveTask(String id, {int seconds = 3}) async {
    await Future.delayed(Duration(seconds: seconds)).then((_) {
      removeTask(id);
    });
  }

  /// clear
  void completeAllTasks() {
    _cancelAllWatchdogs();
    state = const Tasker();
  }

  /// Fase R26: programa el watchdog de la tarea [id].
  void _armWatchdog(String id, Duration timeout) {
    _disarmWatchdog(id);
    _watchdogTimeouts[id] = timeout;
    _watchdogs[id] = Timer(timeout, () => _onWatchdogExpired(id));
  }

  /// Fase R26: cancela el watchdog de la tarea [id] si existía.
  void _disarmWatchdog(String id) {
    _watchdogs.remove(id)?.cancel();
    _watchdogTimeouts.remove(id);
  }

  void _cancelAllWatchdogs() {
    for (final timer in _watchdogs.values) {
      timer.cancel();
    }
    _watchdogs.clear();
    _watchdogTimeouts.clear();
  }

  /// Fase R26: la tarea superó su plazo sin completarse → se marca en error
  /// (mensaje visible en la barra ~4 s) y se retira: el GlobalNotifier nunca
  /// queda girando eterno aunque algún `await` future quede colgado.
  void _onWatchdogExpired(String id) {
    _watchdogs.remove(id);
    _watchdogTimeouts.remove(id);

    final index = state.taskQueue.indexWhere((task) => task.id == id);
    if (index == -1) return; // ya se había retirado por otro camino

    final newQueue = List<Task>.from(state.taskQueue);
    final task = newQueue[index];
    newQueue[index] = task.copyWith(message: '⚠ Timed out: ${task.message}');
    state = state.copyWith(taskQueue: newQueue);

    timedRemoveTask(id, seconds: 4);
  }
}
