import 'package:debug_panel/src/infrastructure/debug_sensitive_keys.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('данные входа и пользователя скрываются в отчёте', () {
    for (final key in [
      'token',
      'pushToken',
      'apnsToken',
      'sessionId',
      'support_visitor_ticket_7',
      'adresses',
      'regionAddresses',
      'supportChatDraft',
      'cartComment',
    ]) {
      expect(isSensitiveStorageKey(key), isTrue, reason: key);
    }
  });

  test('рабочие ключи остаются видны', () {
    for (final key in [
      'isFirstOpen',
      'overrideHost',
      'selectedRegionId',
      'deliveryAddressId',
      'debug_as_state',
    ]) {
      expect(isSensitiveStorageKey(key), isFalse, reason: key);
    }
  });
}
