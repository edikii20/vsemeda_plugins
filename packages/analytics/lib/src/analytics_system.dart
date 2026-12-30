import 'package:analytics/src/commerce_event.dart';
import 'package:flutter/foundation.dart';

typedef AnalyticsParams = Map<String, Object?>;

/// Подключение к одной системе аналитики.
///
/// Обязателен только запуск. Что система умеет, она объявляет интерфейсами
/// ниже: ядро не отправит в неё то, чего она не поддерживает.
abstract class AnalyticsSystem {
  const AnalyticsSystem();

  /// По этому имени систему указывают в получателях события.
  String get id;

  /// Имя для людей: дебаг-панель, логи.
  String get label;

  /// Настройки, без которых запуск невозможен. Если список не пуст, система
  /// не запускается и событий не получает, остальные работают как обычно.
  List<String> get missingSettings => const [];

  /// Запускает SDK. Ошибка означает «не запустилась»: ядро повторит вызов,
  /// поэтому повторный запуск должен быть безопасным.
  Future<void> start();
}

/// Принимает обычные события: имя и параметры.
abstract interface class SendsEvents implements AnalyticsSystem {
  Future<void> send(String name, AnalyticsParams params);
}

/// Принимает электронную коммерцию.
abstract interface class TracksCommerce implements AnalyticsSystem {
  Future<void> reportCommerce(CommerceEvent event);
}

/// Знает, какой пользователь вошёл.
abstract interface class TracksUser implements AnalyticsSystem {
  Future<void> setUser(String id);
}

/// Хранит свойства профиля.
abstract interface class TracksProfile implements AnalyticsSystem {
  Future<void> setProfile({String? city, DateTime? birthDate});
}

/// Собирает ошибки приложения.
abstract interface class TracksErrors implements AnalyticsSystem {
  Future<void> reportError(
    FlutterErrorDetails details, {
    required bool isFatal,
  });

  Future<void> reportErrorGroup(
    String groupId, {
    required String message,
    StackTrace? stackTrace,
  });
}

/// Учитывает открытие приложения по ссылке.
abstract interface class TracksAppOpens implements AnalyticsSystem {
  Future<void> reportAppOpen(String deeplink);
}

/// Принимает источник установки, который определила другая система.
abstract interface class TracksAttribution implements AnalyticsSystem {
  /// [source] — `id` системы, которая определила источник.
  Future<void> reportAttribution(String source, AnalyticsParams data);
}

/// Сама читает разрешение на пуши, но ей нужно сказать, что оно изменилось.
abstract interface class TracksPushPermission implements AnalyticsSystem {
  Future<void> refreshPushPermission();
}
