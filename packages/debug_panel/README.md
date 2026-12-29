# debug_panel

Дебаг-панель для QA и разработки: плавающая кнопка поверх приложения и меню с сетью, логами, аналитикой, оверрайдами, навигацией и производительностью. Работает на Android, iOS и Huawei.

О приложении панель ничего не знает. Данные и действия она берёт из адаптера `DebugPanelHost`: геттер вернул `null` — раздела нет.

## Подключение

```yaml
debug_panel:
  git:
    url: https://github.com/edikii20/vsemeda_plugins.git
    path: packages/debug_panel
    ref: debug_panel-v1.0.0
```

Нужны GetX (`GetMaterialApp`), инициализированный `GetStorage` и Flutter 3.47. Что изменилось в версиях, написано в [CHANGELOG](CHANGELOG.md).

## Использование

Адаптер наследуется, а не реализуется: тогда новый раздел в пакете не сломает сборку приложения.

```dart
class AppDebugHost extends DebugPanelHost {
  const AppDebugHost();

  @override
  bool get enabled => Env.env != 'prod';

  @override
  DebugAppInfo get appInfo => const DebugAppInfo(brand: 'app', env: 'dev');

  @override
  DebugChangelogProvider? get changelog => const DebugAssetChangelog();
}
```

```dart
await GetStorage.init();
DebugPanel.configure(const AppDebugHost()); // до сервисов, которые спрашивают isEnabled
// …регистрация сервисов…
DebugPanel.init();

GetMaterialApp(
  builder: (_, child) => DebugPanelOverlay(child: child!),
  navigatorObservers: [if (DebugPanel.isEnabled) DebugNavigatorObserver()],
);

dio.interceptors.addAll([
  if (DebugPanel.isEnabled) DebugNetworkInterceptor(),
  if (DebugPanel.isEnabled) DebugNetworkFaultInterceptor(),
]);
```

Данные приложение передаёт само:

- `DebugBuffers.pushLog` — логи и ошибки;
- `DebugBuffers.pushAnalytics` — события аналитики;
- `DebugBuffers.pushGetxLog` — журнал GetX;
- `DebugDeeplinkRecorder.record` — входящие диплинки.

`DebugNetworkFaultInterceptor` ставится сразу после `DebugNetworkInterceptor`: подменённая ошибка должна попасть в запись запроса.

## Что нужно знать

- Панель включена, если `enabled` вернул `true` или сборка сделана с `--dart-define=DEBUG_MENU=true`. Выключенная панель ничего не рисует и не записывает.
- Чтобы код панели не попал в прод, подключайте её под константой, известной при компиляции.
- В панели видны токены и ответы сервера целиком. В продовую сборку её не включают.
- В отчёте значения ключей хранилища с данными входа и пользователя заменяются на `<masked>`. Список слов — в `debug_sensitive_keys.dart`. Логи и события аналитики в отчёт попадают как есть.
