/// Keep a user-facing device name on one line and bound its size without
/// splitting Unicode scalar values. Directional overrides are not names.
String? normalizeDeviceAlias(String? name) {
  if (name == null) return null;
  final cleaned = name
      .replaceAll(RegExp(r'[\x00-\x1f\x7f-\x9f\u202a-\u202e\u2066-\u2069]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (cleaned.isEmpty) return null;
  return String.fromCharCodes(cleaned.runes.take(64)).trimRight();
}

/// A stored alias may be user-selected, even on older releases where the app
/// did not distinguish a manual alias from an automatically generated one.
String resolveDeviceAlias({String? savedAlias, String? systemName, required String platformName}) {
  return normalizeDeviceAlias(savedAlias) ?? normalizeDeviceAlias(systemName) ?? platformName;
}
