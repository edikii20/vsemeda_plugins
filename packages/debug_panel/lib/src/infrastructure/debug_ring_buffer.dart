import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Reactive ring-buffer фиксированного размера для дебага.
///
/// Использует `ValueNotifier<List<T>>`, чтобы UI подписывался через
/// `ValueListenableBuilder` без зависимости от GetX. Каждое добавление
/// создаёт новый список (мелкие, ≤ maxSize) — push в `add()` остаётся O(N),
/// но N маленький (100-500), а UI получает изменения автоматически.
class DebugRingBuffer<T> extends ValueNotifier<List<T>> {
  final int maxSize;
  bool paused = false;
  List<T>? _pending;

  DebugRingBuffer({required this.maxSize}) : super(const []);

  void add(T item) {
    if (paused) return;
    final next = [...(_pending ?? value), item];
    if (next.length > maxSize) {
      next.removeRange(0, next.length - maxSize);
    }
    _publish(next);
  }

  void clear() {
    _publish(const []);
  }

  void setPaused({required bool paused}) {
    this.paused = paused;
    touch();
  }

  /// Принудительно нотифицирует подписчиков, не меняя содержимое (через
  /// создание новой ссылки на список). Нужно, когда внутреннее состояние
  /// элемента было изменено мутацией (например, NetworkEntry.responseBody
  /// заполнился позже).
  void touch() {
    _publish(List<T>.of(_pending ?? value));
  }

  void _publish(List<T> next) {
    if (!_isFrameInProgress) {
      _pending = null;
      value = next;
      return;
    }
    final isScheduled = _pending != null;
    _pending = next;
    if (isScheduled) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final pending = _pending;
      _pending = null;
      if (pending != null) value = pending;
    });
  }

  /// Логи пишутся и до `WidgetsFlutterBinding.ensureInitialized()`: биндинга
  /// ещё нет, значит, и кадра тоже.
  static bool get _isFrameInProgress {
    try {
      return SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks;
    } on Object catch (_) {
      return false;
    }
  }
}
