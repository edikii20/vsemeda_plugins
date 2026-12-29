import 'dart:async';
import 'package:flutter/widgets.dart' show IconData;

/// Точка интеграции debug-панели с конкретным приложением.
///
/// Приложение наследует [DebugPanelHost] и передаёт его в
/// `DebugPanel.configure(host)` в самом начале `main()`. Панель сама по себе
/// не знает ничего про приложение — все специфичные данные и действия она
/// получает отсюда.
///
/// Любая возможность опциональна: если соответствующий геттер вернёт `null`,
/// связанная секция просто не появится в меню. Так одну и ту же панель можно
/// подключить к любому проекту, реализовав ровно те адаптеры, что нужны.
/// Наследуй через `extends`: тогда новый раздел панели не сломает сборку.
abstract class DebugPanelHost {
  const DebugPanelHost();

  /// Доступна ли панель в текущем билде. Обычно считается приложением из его
  /// окружения (dev/stage → true, prod → false). Компайл-тайм флаг
  /// `--dart-define=DEBUG_MENU=true` включает панель поверх этого значения.
  bool get enabled;

  /// Базовая информация о сборке (шапка «О сборке», отчёт).
  DebugAppInfo get appInfo;

  /// Идентификаторы пользователя/устройства и logout. `null` → секция скрыта.
  DebugIdentityProvider? get identity => null;

  /// Просмотр/переключение backend-хоста. `null` → секция «Окружение» скрыта.
  DebugEnvironmentController? get environment => null;

  /// Просмотр/оверрайд remote-config. `null` → секция «Remote Config» скрыта.
  DebugOverridesController? get remoteConfig => null;

  /// Просмотр/оверрайд настроек приложения, полученных с бэка (AppSettings).
  /// `null` → секция «App Settings» скрыта.
  DebugOverridesController? get appSettings => null;

  /// Переключатели отправки событий по сервисам аналитики (секция
  /// «Аналитика»). `null` → блок скрыт.
  DebugTogglesController? get analyticsSending => null;

  /// Текущий стек маршрутов приложения (для вкладки «Навигация»).
  /// `null` → показывается только история переходов из наблюдателя панели.
  DebugRouteStackProvider? get routeStack => null;

  /// Ключи обучающих showcase'ей (сброс/пометка «просмотрено»).
  /// `null`/пусто → секция скрыта.
  List<DebugShowcaseKey>? get showcases => null;

  /// Текущая локаль приложения (строкой, напр. `ru-RU`). `null` → берётся из Get.
  String? get currentLocale => null;

  /// Повторный вызов диплинка из истории. `null` → реплей недоступен
  /// (история всё равно показывается).
  Future<void> Function(Uri uri)? get replayDeeplink => null;

  /// Шаблоны диплинков приложения (`app-x://order/{id}`) — секция «Маршруты»:
  /// тап подставляет шаблон в поле, запуск — через [replayDeeplink].
  /// `null`/пусто → секция скрыта.
  List<String>? get deeplinkTemplates => null;

  /// Changelog билда («что нового» по версиям) для QA. `null` → секция скрыта.
  DebugChangelogProvider? get changelog => null;

  /// Сброс онбординга / first-run флагов, чтобы онбординг и showcase
  /// показались заново. `null` → действие скрыто.
  Future<void> Function()? get resetOnboarding => null;

  List<DebugInspector>? get inspectors => null;

  /// Очистка собственных кэшей картинок приложения (свои CacheManager'ы) —
  /// вызывается вместе с очисткой DefaultCacheManager. `null` → только он.
  Future<void> Function()? get clearImageCache => null;
}

abstract class DebugInspector {
  String get title;

  IconData get icon;

  List<DebugInspectorBlock> snapshot();

  Stream<DebugInspectorBlock>? get events;

  List<DebugInspectorAction> get actions;
}

class DebugInspectorAction {
  final String label;
  final String? subtitle;
  final bool? value;
  final FutureOr<void> Function() onTap;

  const DebugInspectorAction(
    this.label, {
    required this.onTap,
    this.subtitle,
    this.value,
  });
}

enum DebugInspectorTone { neutral, green, red, blue, purple, orange }

class DebugInspectorChip {
  final String label;
  final DebugInspectorTone tone;
  final bool selected;

  const DebugInspectorChip(
    this.label, {
    this.tone = DebugInspectorTone.neutral,
    this.selected = false,
  });
}

class DebugInspectorRow {
  final String? label;
  final String? value;
  final List<DebugInspectorChip> chips;

  const DebugInspectorRow(this.label, {this.value, this.chips = const []});
}

class DebugInspectorBlock {
  final String title;
  final String? subtitle;
  final String? trailing;
  final DebugInspectorTone tone;
  final List<DebugInspectorChip> chips;
  final List<DebugInspectorRow> rows;

  const DebugInspectorBlock({
    required this.title,
    this.subtitle,
    this.trailing,
    this.tone = DebugInspectorTone.neutral,
    this.chips = const [],
    this.rows = const [],
  });
}

/// Одна версия в changelog билда.
class DebugChangelogVersion {
  final String version;
  final String? build;
  final String? date;
  final List<DebugChangelogSection> sections;

  const DebugChangelogVersion({
    required this.version,
    this.build,
    this.date,
    this.sections = const [],
  });
}

class DebugChangelogSection {
  final String title;
  final List<String> changes;

  const DebugChangelogSection({required this.title, this.changes = const []});
}

/// Поставщик changelog'а. Загрузка асинхронная — можно читать из bundled-ассета
/// (напр. генерируемого CI из git) или из сети.
abstract class DebugChangelogProvider {
  /// Список версий, новее — выше.
  Future<List<DebugChangelogVersion>> load();
}

/// Базовая информация о сборке.
class DebugAppInfo {
  final String brand;
  final String env;
  final String? appVersion;
  final String? buildNumber;
  final String? bundleId;

  const DebugAppInfo({
    required this.brand,
    required this.env,
    this.appVersion,
    this.buildNumber,
    this.bundleId,
  });
}

/// Одно поле для отображения в списках (Identity и т.п.).
class DebugField {
  final String label;
  final String? value;
  final bool monospace;

  /// Чувствительное значение — по умолчанию маскируется, раскрывается по
  /// кнопке «показать» / тапу-копированию.
  final bool sensitive;

  const DebugField(
    this.label,
    this.value, {
    this.monospace = true,
    this.sensitive = false,
  });
}

/// Идентичность пользователя/устройства.
abstract class DebugIdentityProvider {
  /// Произвольный упорядоченный список полей (User ID, device id, ad id, ...).
  List<DebugField> get fields;

  /// JWT для декодирования и показа payload/expiry. `null` — нет токена.
  String? get authToken => null;

  /// FCM push-токен (маскируется, копируется). `null` — нет.
  String? get pushToken => null;

  /// APNS-токен. `null` — нет.
  String? get apnsToken => null;

  /// Выход из аккаунта.
  Future<void> logout();
}

/// Пресет backend-хоста.
class DebugHostPreset {
  final String label;
  final String url;
  const DebugHostPreset(this.label, this.url);
}

/// Управление backend-хостом.
abstract class DebugEnvironmentController {
  String get currentHost;
  String get defaultHost;
  bool get isHostOverridden;
  List<DebugHostPreset> get presets;
  void changeHost(String url);
  void resetHost();
}

/// Ключ showcase'а в персистентном хранилище (bool). Тоггл/сброс панель
/// делает сама через GetStorage.
class DebugShowcaseKey {
  final String storageKey;
  final String label;
  const DebugShowcaseKey(this.storageKey, this.label);
}

/// Снимок стека маршрутов приложения.
abstract class DebugRouteStackProvider {
  /// Имена маршрутов снизу-вверх (первый — корень, последний — верхний).
  List<String> get stackNames;
}

/// Тип значения переопределяемого ключа — управляет редактором оверрайда.
enum DebugOverrideType { boolean, number, string, nullableNumber }

/// Одна запись (ключ) для отображения/редактирования в секции оверрайдов.
class DebugOverrideEntry {
  final String name;
  final DebugOverrideType type;
  final String typeLabel;

  /// Текущее эффективное значение (с учётом оверрайда), строкой.
  final String currentValue;

  /// Значение по умолчанию, строкой.
  final String defaultValue;
  final bool isOverridden;

  /// Фиксированный набор допустимых значений. Если задан и непуст, редактор
  /// показывает выбор из этих значений вместо свободного ввода (актуально для
  /// строковых A-B-флагов вроде `control` / `call_first`). `null` — свободный ввод.
  final List<String>? allowedValues;

  const DebugOverrideEntry({
    required this.name,
    required this.type,
    required this.typeLabel,
    required this.currentValue,
    required this.defaultValue,
    required this.isOverridden,
    this.allowedValues,
  });
}

/// Просмотр и локальные оверрайды набора ключей (remote-config, app-settings…).
abstract class DebugOverridesController {
  /// Поддерживает ли адаптер запись оверрайдов (иначе — только просмотр).
  bool get supportsOverrides;

  /// Все ключи с текущими значениями (снимок; панель перечитывает при setState).
  List<DebugOverrideEntry> get entries;

  /// Перечитать значения из источника (сервер/бэкенд).
  Future<void> refresh();

  /// Записать оверрайд из «сырого» ввода (строка из редактора). Адаптер сам
  /// парсит под тип ключа.
  Future<void> setOverride(String name, String rawInput);

  Future<void> clearOverride(String name);
  Future<void> clearAll();
}

/// Один булев переключатель.
class DebugToggleEntry {
  final String key;
  final String label;
  final bool value;
  final bool defaultValue;

  const DebugToggleEntry({
    required this.key,
    required this.label,
    required this.value,
    required this.defaultValue,
  });
}

/// Набор булевых переключателей, которые хранит и применяет приложение.
abstract class DebugTogglesController {
  /// Снимок текущих значений (панель перечитывает при setState).
  List<DebugToggleEntry> get entries;

  Future<void> setValue(String key, {required bool value});
}
