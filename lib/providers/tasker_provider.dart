import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/models/task.dart';
import 'package:sagahelper/models/tasker.dart';

/// Plazo por defecto del watchdog de tareas. Si una tarea sigue activa sin
/// completarse ni recibir progreso durante este tiempo, se marca en error y
/// se retira. Por encima del peor caso del perfil datos (15 s × 4 intentos +
/// backoff ≈ 64 s) para no matar flujos legítimos.
const Duration kTaskWatchdogTimeout = Duration(seconds: 90);

/// Plazo del watchdog para la descarga de gamedata: puede tardar minutos en
/// conexiones lentas; se reinicia en cada `updateTask` (arranque y fin de
/// cada archivo), así que solo salta si el progreso se detiene.
const Duration kTaskWatchdogDownload = Duration(minutes: 5);

final taskerProvider = NotifierProvider<TaskerNotifier, Tasker>(TaskerNotifier.new);

class TaskerNotifier extends Notifier<Tasker> {
  final Map<String, Duration> _watchdogTimeouts = {};
  final Map<String, Timer> _watchdogs = {};

  @override
  build() {
    ref.onDispose(_cancelAllWatchdogs);
    return const Tasker();
  }

  /// [watchdog] (por defecto [kTaskWatchdogTimeout]) es el plazo máximo que la
  /// tarea puede estar activa sin progreso; al expirar se marca en error y se
  /// retira (sin `timedRemoveTask` explícito quedaría en la cola para siempre
  /// y el GlobalNotifier giraría eterno).
  String addTask(String message, {Duration? watchdog}) {
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final newTask = Task(id: id, message: message);

    state = state.copyWith(
      taskQueue: [...state.taskQueue, newTask],
    );

    _armWatchdog(id, watchdog ?? kTaskWatchdogTimeout);

    return id;
  }

  String updateTask(String id, String message) {
    final index = state.taskQueue.indexWhere((task) => task.id == id);
    if (index == -1) return id;

    final updatedTask = state.taskQueue[index].copyWith(message: message);
    final newQueue = List<Task>.from(state.taskQueue);
    newQueue[index] = updatedTask;

    state = state.copyWith(taskQueue: newQueue);

    // Hubo progreso: se reinicia el plazo del watchdog con el plazo asignado
    // a ESTA tarea (download usa uno más largo).
    _armWatchdog(id, _watchdogTimeouts[id] ?? kTaskWatchdogTimeout);

    return id;
  }

  void removeTask(String id) {
    _disarmWatchdog(id);
    state = state.copyWith(
      taskQueue: state.taskQueue.where((task) => task.id != id).toList(),
    );
  }

  Future<void> timedRemoveTask(String id, {int seconds = 3}) async {
    await Future.delayed(Duration(seconds: seconds)).then((_) {
      removeTask(id);
    });
  }

  void completeAllTasks() {
    _cancelAllWatchdogs();
    state = const Tasker();
  }

  void _armWatchdog(String id, Duration timeout) {
    _disarmWatchdog(id);
    _watchdogTimeouts[id] = timeout;
    _watchdogs[id] = Timer(timeout, () => _onWatchdogExpired(id));
  }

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

  /// La tarea superó su plazo sin completarse: se marca en error (mensaje
  /// visible en la barra ~4 s) y se retira; el GlobalNotifier nunca queda
  /// girando eterno aunque algún `await` quede colgado.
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
