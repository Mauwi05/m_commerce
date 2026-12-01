import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_keys.dart';

/// Modelo de cada imagen devuelta por el buscador visual de Serper.dev.
class SerperImageResult {
  final String title;
  final String imageUrl; // Imagen en alta resolución del sitio origen
  final String thumbnailUrl; // Miniatura servida por el CDN de Google (rápida y sin bloqueo CORS)
  final String source;

  SerperImageResult({
    required this.title,
    required this.imageUrl,
    required this.thumbnailUrl,
    required this.source,
  });

  factory SerperImageResult.fromJson(Map<String, dynamic> json) {
    return SerperImageResult(
      title: json['title'] ?? '',
      imageUrl: json['imageUrl'] ?? '',
      thumbnailUrl: json['thumbnailUrl'] ?? json['imageUrl'] ?? '',
      source: json['source'] ?? '',
    );
  }
}

/// Servicio HTTP para buscar únicamente ilustraciones, logos y arte gráfico (excluyendo fotos de ropa/mockups).
class SerperService {
  static final Uri _endpoint = Uri.parse('https://google.serper.dev/images');

  /// Palabras bloqueadas para evitar que aparezcan fotos de playeras, sudaderas o mockups ya hechos.
  static final RegExp _blockedApparelTerms = RegExp(
    r'\b(t-shirt|tshirt|shirt|shirts|tee|tees|hoodie|hoodies|sweatshirt|mockup|mockups|apparel|clothing|garment|playera|playeras|camisa|camisas|camiseta|camisetas|sudadera|merch|tank\s*top|jersey|pullover)\b',
    caseSensitive: false,
  );

  /// Variaciones de estilo limpias (sin operadores prohibidos) para renovar resultados al pedir más opciones.
  static const List<String> _styleVariations = [
    'illustration vector sticker artwork',
    'graphic art logo illustration',
    'character poster artwork illustration',
    'minimalist aesthetic vector art',
  ];

  /// Busca ilustraciones limpias del tema indicado excluyendo prendas de ropa.
  /// `page` permite traer lotes distintos cuando el usuario pide ver otras opciones.
  Future<List<SerperImageResult>> searchDesigns(
    String query, {
    int page = 1,
  }) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return [];

    // Consulta limpia sin operadores especiales (- o "") porque el plan gratuito de Serper los rechaza con 400.
    final variation =
        _styleVariations[(page - 1) % _styleVariations.length];
    final searchQuery = '$cleanQuery $variation';

    final response = await http.post(
      _endpoint,
      headers: {
        'X-API-KEY': ApiKeys.serperApiKey,
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'q': searchQuery,
        'num': 30,
        'page': page,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Error Serper (${response.statusCode}): ${response.body}',
      );
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final rawImages = (data['images'] as List<dynamic>?) ?? [];

    final allParsed = rawImages
        .map((item) => SerperImageResult.fromJson(item as Map<String, dynamic>))
        .where((img) => img.thumbnailUrl.isNotEmpty)
        .toList();

    // Segundo filtro en cliente: descarta cualquier resultado cuyo título o URL mencione ropa o mockups.
    final filtered = allParsed.where((img) {
      final combinedText = '${img.title} ${img.imageUrl} ${img.source}';
      return !_blockedApparelTerms.hasMatch(combinedText);
    }).toList();

    return (filtered.isNotEmpty ? filtered : allParsed).take(12).toList();
  }
}
