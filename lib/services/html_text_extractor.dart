/// Convierte el HTML de una página en texto plano para pasárselo a la IA.
///
/// No interpreta la receta: solo quita lo que no es contenido (scripts,
/// estilos, menús, etiquetas) y deja el texto legible. Si la página publica
/// datos estructurados (JSON-LD), se añaden al principio tal cual, porque
/// suelen traer la receta completa y ordenada.
class HtmlTextExtractor {
  /// Límite de caracteres enviados al modelo, para no pasarse de contexto.
  static const int maxChars = 15000;

  static String extract(String html) {
    final jsonLd = _jsonLdBlocks(html);

    var text = html
        // Bloques cuyo contenido no es texto de la página.
        .replaceAll(
          RegExp(
            r'<(script|style|noscript|svg|iframe|template|head|nav|footer|form)\b[^>]*>[\s\S]*?</\1\s*>',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'<!--[\s\S]*?-->'), ' ')
        // Saltos de línea en los elementos de bloque, para conservar la
        // estructura de listas y párrafos.
        .replaceAll(
          RegExp(
            r'<(br|/p|/div|/li|/h[1-6]|/tr|/section|/article|li)\b[^>]*>',
            caseSensitive: false,
          ),
          '\n',
        )
        .replaceAll(RegExp(r'<[^>]+>'), ' ');

    text = decodeEntities(text)
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'[ \t\r\f\v ]+'), ' ').trim())
        .where((l) => l.isNotEmpty)
        .join('\n');

    final buffer = StringBuffer();
    if (jsonLd.isNotEmpty) {
      buffer
        ..writeln('DATOS ESTRUCTURADOS DE LA PÁGINA:')
        ..writeln(jsonLd.join('\n'))
        ..writeln()
        ..writeln('TEXTO DE LA PÁGINA:');
    }
    buffer.write(text);

    final result = buffer.toString();
    return result.length > maxChars ? result.substring(0, maxChars) : result;
  }

  /// Bloques `application/ld+json` que hablan de una receta.
  static List<String> _jsonLdBlocks(String html) {
    final matches = RegExp(
      r'''<script[^>]*type=["']application/ld\+json["'][^>]*>([\s\S]*?)</script>''',
      caseSensitive: false,
    ).allMatches(html);
    return [
      for (final m in matches)
        if (m.group(1)!.contains('Recipe')) m.group(1)!.trim(),
    ];
  }

  static const Map<String, String> _named = {
    'amp': '&',
    'lt': '<',
    'gt': '>',
    'quot': '"',
    'apos': "'",
    'nbsp': ' ',
    'aacute': 'á',
    'eacute': 'é',
    'iacute': 'í',
    'oacute': 'ó',
    'uacute': 'ú',
    'Aacute': 'Á',
    'Eacute': 'É',
    'Iacute': 'Í',
    'Oacute': 'Ó',
    'Uacute': 'Ú',
    'ntilde': 'ñ',
    'Ntilde': 'Ñ',
    'uuml': 'ü',
    'Uuml': 'Ü',
    'iexcl': '¡',
    'iquest': '¿',
    'ordm': 'º',
    'ordf': 'ª',
    'deg': '°',
    'frac12': '½',
    'frac14': '¼',
    'frac34': '¾',
    'hellip': '…',
    'ndash': '–',
    'mdash': '—',
    'laquo': '«',
    'raquo': '»',
    'rsquo': '’',
    'lsquo': '‘',
    'rdquo': '”',
    'ldquo': '“',
  };

  static String decodeEntities(String input) {
    return input.replaceAllMapped(
      RegExp(r'&(#x[0-9a-fA-F]+|#[0-9]+|[a-zA-Z][a-zA-Z0-9]*);'),
      (m) {
        final entity = m.group(1)!;
        int? code;
        if (entity.startsWith('#x') || entity.startsWith('#X')) {
          code = int.tryParse(entity.substring(2), radix: 16);
        } else if (entity.startsWith('#')) {
          code = int.tryParse(entity.substring(1));
        } else {
          return _named[entity] ?? m.group(0)!;
        }
        if (code == null || code <= 0 || code > 0x10FFFF) return m.group(0)!;
        return String.fromCharCode(code);
      },
    );
  }
}
