import 'package:debug_panel/src/gate.dart';
import 'package:get_storage/get_storage.dart';

/// Хранит последние входящие диплинки приложения
/// в `GetStorage` под ключом `debug_deeplink_history`. Используется
/// секцией Deeplinks в Debug Menu. No-op в prod-сборках.
abstract class DebugDeeplinkRecorder {
  static const _key = 'debug_deeplink_history';
  static const _maxHistory = 20;

  /// Вызывается приложением для каждой входящей ссылки.
  static void record(Uri uri) {
    if (!DebugPanelGate.isEnabled) return;
    try {
      final box = GetStorage();
      final raw = box.read<List<dynamic>>(_key);
      final list = raw == null
          ? <String>[]
          : raw.map((e) => e.toString()).toList();
      final url = uri.toString();
      list
        ..remove(url)
        ..insert(0, url);
      while (list.length > _maxHistory) {
        list.removeLast();
      }
      // ignore: discarded_futures — fire-and-forget для debug-логирования
      box.write(_key, list);
    } on Object catch (_) {
      // никогда не должны падать из-за debug-инструмента
    }
  }
}
