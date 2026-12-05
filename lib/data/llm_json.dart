extension LlmJson on Map<Object?, Object?> {
  T read<T extends Object>(String key) {
    final value = this[key];
    if (value is T) return value;
    throw FormatException('$key 형식이 올바르지 않음: $value');
  }

  T? readOrNull<T extends Object>(String key) {
    final value = this[key];
    if (value == null || value is T) return value as T?;
    throw FormatException('$key 형식이 올바르지 않음: $value');
  }

  List<String> readStrings(String key) {
    final value = read<List<Object?>>(key);
    if (value.any((item) => item is! String)) {
      throw FormatException('$key 항목이 문자열이 아님: $value');
    }
    return List<String>.from(value);
  }
}
