import 'dart:convert';

import 'package:aikitchen/services/web_page_fetcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final target = Uri.parse('https://ejemplo.com/receta?id=1');

  test('fuera del navegador pide la URL directamente', () async {
    final requested = <Uri>[];
    final client = MockClient((req) async {
      requested.add(req.url);
      return http.Response.bytes(utf8.encode('<p>Tortilla de patatas</p>'), 200);
    });
    final body = await WebPageFetcher(client: client, isWeb: false).fetch(target);
    expect(requested, [target]);
    expect(body, contains('Tortilla de patatas'));
  });

  test('en navegador usa el proxy y pasa al siguiente si falla', () async {
    final requested = <String>[];
    final client = MockClient((req) async {
      requested.add(req.url.host);
      if (req.url.host == 'r.jina.ai') return http.Response('caído', 522);
      expect(req.url.queryParameters['url'], target.toString());
      return http.Response('<p>Texto de la receta</p>', 200);
    });
    final body = await WebPageFetcher(client: client, isWeb: true).fetch(target);
    expect(requested, ['r.jina.ai', 'api.allorigins.win']);
    expect(body, '<p>Texto de la receta</p>');
  });

  test('si todos fallan lanza un error legible', () async {
    final client = MockClient((_) async => http.Response('', 500));
    expect(
      WebPageFetcher(client: client, isWeb: true).fetch(target),
      throwsA(isA<WebPageFetchException>()),
    );
  });
}
