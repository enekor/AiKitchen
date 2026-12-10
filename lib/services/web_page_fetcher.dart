import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Error al descargar una página, con un mensaje listo para el usuario.
class WebPageFetchException implements Exception {
  WebPageFetchException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Descarga el contenido de una página web para extraer de él una receta.
///
/// En móvil y escritorio la petición va directa. En navegador no se puede:
/// las webs de recetas no envían `Access-Control-Allow-Origin` y el navegador
/// bloquea la lectura (CORS). Ahí la petición pasa por un proxy público que sí
/// añade esa cabecera; como son servicios de terceros y a veces fallan, se
/// prueba con el siguiente de la lista si uno no responde.
class WebPageFetcher {
  WebPageFetcher({http.Client? client, bool? isWeb})
      : _client = client ?? http.Client(),
        _isWeb = isWeb ?? kIsWeb;

  final http.Client _client;
  final bool _isWeb;

  static const Duration _timeout = Duration(seconds: 20);

  /// Proxies para navegador, en orden de preferencia. El primero devuelve el
  /// texto de la página ya limpio; el segundo, el HTML tal cual. Los dos
  /// sirven para la IA.
  static final List<Uri Function(Uri)> webProxies = [
    (u) => Uri.parse('https://r.jina.ai/$u'),
    (u) => Uri.parse(
          'https://api.allorigins.win/raw?url=${Uri.encodeComponent(u.toString())}',
        ),
  ];

  Future<String> fetch(Uri url) async {
    if (!_isWeb) {
      return _get(url, headers: const {'User-Agent': 'Mozilla/5.0'});
    }

    WebPageFetchException? lastError;
    for (final proxy in webProxies) {
      try {
        return await _get(proxy(url));
      } on WebPageFetchException catch (e) {
        debugPrint('Proxy falló para $url: $e');
        lastError = e;
      }
    }
    throw lastError ??
        WebPageFetchException('No se pudo leer esa web desde el navegador.');
  }

  Future<String> _get(Uri uri, {Map<String, String> headers = const {}}) async {
    final http.Response response;
    try {
      response = await _client.get(uri, headers: headers).timeout(_timeout);
    } on http.ClientException catch (e) {
      debugPrint('Error de red leyendo $uri: $e');
      throw WebPageFetchException(
        _isWeb
            ? 'No se pudo leer esa web desde el navegador. Inténtalo de nuevo o usa la app.'
            : 'No se pudo conectar con esa web. Revisa la URL y tu conexión.',
      );
    } on Exception {
      throw WebPageFetchException('La web ha tardado demasiado en responder.');
    }

    if (response.statusCode != 200) {
      throw WebPageFetchException(
        'No se pudo acceder a la URL (código ${response.statusCode})',
      );
    }
    // Sin charset en la cabecera, `http` decodifica como latin1 y estropea
    // tildes y eñes; casi todas las webs actuales van en UTF-8.
    final contentType = response.headers['content-type'] ?? '';
    return contentType.toLowerCase().contains('charset=')
        ? response.body
        : utf8.decode(response.bodyBytes, allowMalformed: true);
  }
}
