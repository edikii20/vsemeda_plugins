import 'package:analytics/src/analytics_system.dart';

/// Всё, что приложение даёт системам. Каждая берёт отсюда только своё.
class AnalyticsSetup {
  const AnalyticsSetup({
    required this.env,
    this.startEvent,
    this.isMindboxCustomerCreated = false,
    this.onPushLink,
    this.onDeferredLink,
    this.onAppsFlyerUid,
    this.onFacebookAnonymousId,
    this.onAttribution,
    this.errorEnvironment = const {},
  });

  /// Значение настройки по имени, например из `.env`. Имена, которые нужны
  /// системе, перечислены в README.
  final String? Function(String name) env;

  /// Событие AppMetrica, которое уходит первым сразу после запуска.
  final String? startEvent;

  /// Создавать покупателя Mindbox при установке и сразу подписывать его.
  final bool isMindboxCustomerCreated;

  /// Ссылка из нажатого пуша, который прислала система аналитики.
  final void Function(String link)? onPushLink;

  /// Ссылка, по которой установили приложение.
  final void Function(String link)? onDeferredLink;

  /// Идентификатор установки в AppsFlyer.
  final void Function(String? uid)? onAppsFlyerUid;
  final void Function(String? id)? onFacebookAnonymousId;

  /// Откуда пришла установка: рекламная сеть, кампания и так далее.
  /// `source` — `id` системы, которая это определила.
  final void Function(String source, AnalyticsParams data)? onAttribution;

  /// Свойства, которые добавляются к каждой ошибке.
  final Map<String, String> errorEnvironment;
}
