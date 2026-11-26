/// Texto para comparar en un buscador: en minúsculas, sin tildes ni
/// diéresis (también la ñ como n), sin puntos, apóstrofos ni comillas
/// (rectos o tipográficos: en iOS "O'Higgins" llega como "O’Higgins"), con
/// guiones, barras y otros signos como espacio y los espacios repetidos
/// juntos. Así "union angamos" encuentra "Unión Angamos" y "o’higgins",
/// "Bdo. O'Higgins".
String foldForSearch(String text) {
  final out = StringBuffer();
  for (final rune in text.toLowerCase().runes) {
    final char = String.fromCharCode(rune);
    if (_dropped.contains(char)) continue;
    out.write(_asSpace.contains(char) ? ' ' : (_plain[char] ?? char));
  }
  return out.toString().trim().replaceAll(RegExp(r'\s+'), ' ');
}

/// ¿[text] coincide con lo buscado en [query]? Ambos se pliegan con
/// [foldForSearch] y se comparan sin espacios, así que "ohiggins",
/// "o higgins", "bdo o", "ul bolzhauser" y "shaub fc" encuentran su club.
/// Una búsqueda vacía coincide con todo.
bool matchesSearch(String text, String query) =>
    _compact(foldForSearch(text)).contains(_compact(foldForSearch(query)));

String _compact(String folded) => folded.replaceAll(' ', '');

/// Se quitan: puntos, apóstrofos y comillas (rectos y tipográficos).
const _dropped = {
  '.', "'", '’', '‘', '‚', '‛', 'ʼ', '´', '`', '"', '“', '”', '„', '«', '»',
};

/// Separan como un espacio: guiones, rayas, barras y signos de puntuación.
const _asSpace = {
  '-', '‐', '‑', '‒', '–', '—', '_', '/', '\\', ',', ';', ':', '(', ')',
  '&', '+', '·',
};

const _plain = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
  'ñ': 'n', 'ç': 'c',
};
