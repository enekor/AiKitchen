import 'package:aikitchen/services/html_text_extractor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('quita scripts, estilos y etiquetas y conserva el texto', () {
    const html = '''
<html><head><title>X</title><style>.a{color:red}</style></head>
<body><nav>Menú</nav><script>var a = 1;</script>
<h1>Tortilla de patatas</h1>
<ul><li>4 huevos</li><li>500 g de patatas</li></ul>
<p>Fre&iacute;r las patatas &amp; batir los huevos.</p>
</body></html>''';
    final text = HtmlTextExtractor.extract(html);
    expect(text, contains('Tortilla de patatas'));
    expect(text, contains('4 huevos\n'));
    expect(text, contains('Freír las patatas & batir los huevos.'));
    expect(text, isNot(contains('var a')));
    expect(text, isNot(contains('color:red')));
    expect(text, isNot(contains('Menú')));
    expect(text, isNot(contains('<')));
  });

  test('incluye el JSON-LD de la receta aunque esté en el head', () {
    const html = '''
<html><head><script type="application/ld+json">{"@type":"Recipe","name":"Gazpacho"}</script></head>
<body><p>Hola</p></body></html>''';
    final text = HtmlTextExtractor.extract(html);
    expect(text, contains('"name":"Gazpacho"'));
    expect(text, contains('Hola'));
  });

  test('recorta textos muy largos', () {
    final html = '<p>${'a' * 50000}</p>';
    expect(HtmlTextExtractor.extract(html).length, HtmlTextExtractor.maxChars);
  });
}
