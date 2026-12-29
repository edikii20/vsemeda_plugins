import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:webim/webim.dart';

void main() {
  test('собирает поля и подпись', () {
    final json = webimVisitorFields(
      hash: 'hash',
      fields: {'id': '7', 'email': 'user@example.com'},
    );

    expect(jsonDecode(json!), {
      'hash': 'hash',
      'fields': {'id': '7', 'email': 'user@example.com'},
    });
  });

  test('без подписи или поля вход невозможен', () {
    expect(webimVisitorFields(hash: null, fields: {'id': '7'}), isNull);
    expect(webimVisitorFields(hash: '', fields: {'id': '7'}), isNull);
    expect(webimVisitorFields(hash: 'hash', fields: {'id': null}), isNull);
    expect(webimVisitorFields(hash: 'hash', fields: {'id': ''}), isNull);
    expect(webimVisitorFields(hash: 'hash', fields: {}), isNull);
  });
}
