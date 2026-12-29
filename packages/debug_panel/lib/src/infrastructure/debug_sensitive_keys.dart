final _sensitive = RegExp(
  r'token|secret|passw|jwt|session|ticket|phone|email|ad{1,2}ress(?!Id)|draft|comment',
  caseSensitive: false,
);

/// Значение такого ключа хранилища не попадает в отчёт: отчётом делятся в
/// чатах, а под ключом лежат данные входа или пользователя.
bool isSensitiveStorageKey(String key) => _sensitive.hasMatch(key);
